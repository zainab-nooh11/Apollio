//
//  AdminFirestoreServices.swift
//  Apollio
//
//  Created by Zahra on 24/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

// The real (Firebase) versions of the admin services.
// This is the ONLY admin file that imports Firebase. The screens never see it:
// they talk to the AdminContentService / AdminStatsService protocols, exactly like with the demo versions.
// Firestore data:
//   users/{uid}                    status, statusReason, reportCount ...
//   users/{uid}/warnings/{id}      messages from the admins
//   quizzes/{id}                   status = draft / published / removed
//   quizzes/{id}/private/answers   the correct answers (read and saved through QuizService)

// MARK: - Choosing real or demo

enum AdminServiceFactory {
    /// Real Firestore services when Firebase is on, otherwise the demo ones (previews, no GoogleService-Info.plist).
    @MainActor
    static func content() -> any AdminContentService {
        guard FirebaseSetup.isConfigured else { return MockAdminContentService.shared }
        return FirestoreAdminContentService(quizzes: FirestoreQuizService(), categories: FirestoreCategoryService())
    }

    @MainActor
    static func stats() -> any AdminStatsService {
        FirebaseSetup.isConfigured ? FirestoreAdminStatsService() : MockAdminStatsService()
    }
}

// MARK: - Dashboard numbers

/// Counts on the server, so the app never downloads every player or report just to show a number.
@MainActor
final class FirestoreAdminStatsService: AdminStatsService {
    private let db = Firestore.firestore()

    func fetchStats() async throws -> AdminStats {
        try await ServiceError.wrap {
            async let users = count(db.collection("users").whereField("role", isEqualTo: "player"))
            async let reports = count(db.collection("reports").whereField("status", isEqualTo: "open"))
            async let live = count(db.collection("challenges").whereField("status", isEqualTo: "live"))
            return try await AdminStats(users: users, openReports: reports, liveChallenges: live)
        }
    }

    private func count(_ query: Query) async throws -> Int {
        try await query.count.getAggregation(source: .server).count.intValue
    }
}

// MARK: - Users and quizzes

/// Users, quizzes, challenges, categories and reports, all real.
@MainActor
final class FirestoreAdminContentService: AdminContentService {
    private let db = Firestore.firestore()
    private let quizService: any QuizService
    private let categoryService: any CategoryService
    private let reportService = FirestoreReportService()

    /// What the admin did to an item (removed / edited), so it can be saved on the report when it is resolved.
    private var lastActions: [String: String] = [:]

    init(quizzes: any QuizService, categories: any CategoryService) {
        self.quizService = quizzes
        self.categoryService = categories
    }

    private var users: CollectionReference { db.collection("users") }
    private var quizzes: CollectionReference { db.collection("quizzes") }
    private var challenges: CollectionReference { db.collection("challenges") }
    private var reports: CollectionReference { db.collection("reports") }

    // MARK: Users

    func fetchUsers() async throws -> [ManagedUser] {
        try await ServiceError.wrap {
            let snapshot = try await users.whereField("role", isEqualTo: "player").getDocuments()
            return FirestoreCoding.decodeAll(AppUser.self, from: snapshot)
                .map(Self.managed)
                .sorted { $0.joined > $1.joined }
        }
    }

    func fetchUser(id: String) async throws -> ManagedUser {
        try await ServiceError.wrap {
            guard let user = try FirestoreCoding.decode(AppUser.self, from: try await users.document(id).getDocument())
            else { throw ServiceError.notFound }
            return Self.managed(user)
        }
    }

    func sendWarning(userID: String, message: String) async throws {
        let text = NoticeText.warning(message)
        try await addWarning(to: userID, kind: "warning", title: text.title, message: text.message)
    }

    func setUserSuspended(userID: String, suspended: Bool, reason: String?) async throws {
        try await ServiceError.wrap {
            try await users.document(userID).updateData([
                "status": suspended ? "suspended" : "active",
                "statusReason": Self.reasonValue(reason, keep: suspended)
            ])
        }
        // The player sees the message inside the app (a suspended player can't log in, so it waits there).
        let text = suspended ? NoticeText.suspended(reason: reason) : NoticeText.unsuspended()
        try await addWarning(to: userID, kind: "moderation", title: text.title, message: text.message)
    }

    /// Soft delete: the account is blocked, not erased (the free plan can't delete someone else's login).
    func removeUser(userID: String, reason: String?) async throws {
        try await ServiceError.wrap {
            try await users.document(userID).updateData([
                "status": "removed",
                "statusReason": Self.reasonValue(reason, keep: true)
            ])
        }
    }

    /// The reason text, or "delete this field" when there is none (or the player is being unsuspended).
    private static func reasonValue(_ reason: String?, keep: Bool) -> Any {
        let text = reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return keep && !text.isEmpty ? text : FieldValue.delete()
    }

    private func addWarning(to userID: String, kind: String, title: String, message: String) async throws {
        guard let adminID = Auth.auth().currentUser?.uid else { throw ServiceError.permissionDenied }
        _ = try await ServiceError.wrap {
            try await users.document(userID).collection("warnings").addDocument(data: [
                "kind": kind,
                "title": String(title.prefix(100)),
                "message": message,
                "adminId": adminID,
                "isRead": false,
                "createdAt": FieldValue.serverTimestamp()
            ])
        }
    }

    private static func managedStatus(_ status: AppUser.Status) -> UserStatus {
        switch status {
        case .active:    return .active
        case .suspended: return .suspended
        case .removed:   return .removed
        }
    }

    private static func managedStatus(_ status: Quiz.Status) -> QuizStatus {
        switch status {
        case .draft:     return .draft
        case .published: return .published
        case .removed:   return .removed
        }
    }

    private static func managed(_ user: AppUser) -> ManagedUser {
        ManagedUser(
            id: user.id,
            name: user.fullName,
            username: user.username,
            email: user.email,
            status: Self.managedStatus(user.status),
            level: user.level,
            challengesMade: user.stats.challengesCreated,
            reports: user.reportCount,
            joined: user.createdAt ?? .distantPast
        )
    }

    // MARK: Quizzes

    func fetchQuizzes() async throws -> [ManagedQuiz] {
        try await ServiceError.wrap {
            let snapshot = try await quizzes.getDocuments()
            let names = await categoryNames()
            return FirestoreCoding.decodeAll(Quiz.self, from: snapshot)
                .sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
                .map { Self.managed($0, categoryNames: names, challenges: 0) }
        }
    }

    func fetchQuiz(id: String) async throws -> ManagedQuiz {
        try await ServiceError.wrap {
            // QuizService also loads the correct answers (admins are allowed to read them).
            guard let quiz = try await quizService.quiz(id: id) else { throw ServiceError.notFound }
            let names = await categoryNames()
            let challenges = (try? await db.collection("challenges").whereField("quizId", isEqualTo: id)
                .count.getAggregation(source: .server).count.intValue) ?? 0
            return Self.managed(quiz, categoryNames: names, challenges: challenges)
        }
    }

    /// Saves the new title and questions. Everything else about the quiz (owner, category, counters) stays as it was.
    func updateQuiz(_ edited: ManagedQuiz) async throws {
        try await ServiceError.wrap {
            guard var quiz = try await quizService.quiz(id: edited.id) else { throw ServiceError.notFound }
            let oldQuestions = Dictionary(quiz.questions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            quiz.title = edited.title

            // The category is typed by name: find the real category and save its id.
            let categories = (try? await categoryService.categories()) ?? []
            let currentName = categories.first(where: { $0.id == quiz.categoryId })?.name ?? quiz.categoryId
            var newCategoryName = currentName
            if edited.category.caseInsensitiveCompare(currentName) != .orderedSame {
                guard let match = categories.first(where: { $0.name.caseInsensitiveCompare(edited.category) == .orderedSame }) else {
                    throw AdminEditError.unknownCategory
                }
                quiz.categoryId = match.id
                newCategoryName = match.name
            }

            quiz.questions = edited.questions.map { question in
                var saved = oldQuestions[question.id] ?? Question(
                    id: question.id,
                    type: question.options.count == 2 ? .trueFalse : .multipleChoice,
                    text: question.text,
                    options: question.options,
                    correctIndex: question.correctIndex
                )
                saved.text = question.text
                saved.options = question.options
                saved.correctIndex = question.correctIndex
                return saved
            }
            try await quizService.update(quiz)

            // Challenges keep their own copy of the quiz name and category, so the players see the change too.
            // (Needs the rule in "Rules to add - admin edits".) If the rule isn't published yet, the quiz itself is still saved.
            if let linked = try? await db.collection("challenges").whereField("quizId", isEqualTo: edited.id).getDocuments(),
               !linked.documents.isEmpty {
                try? await FirestoreCoding.update(
                    linked.documents.map(\.reference),
                    with: ["quizTitle": quiz.title, "categoryId": quiz.categoryId, "categoryName": newCategoryName],
                    in: db
                )
            }
        }
        lastActions[edited.id] = "edited"
    }

    /// Marks the quiz as removed. It stays in the list under the "Removed" filter.
    func deleteQuiz(id: String) async throws {
        try await ServiceError.wrap {
            try await quizzes.document(id).updateData(["status": "removed"])
        }
        lastActions[id] = "removed"
    }

    private func categoryNames() async -> [String: String] {
        let categories = (try? await categoryService.categories()) ?? []
        return Dictionary(categories.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    private static func managed(_ quiz: Quiz, categoryNames: [String: String], challenges: Int) -> ManagedQuiz {
        ManagedQuiz(
            id: quiz.id,
            title: quiz.title,
            category: categoryNames[quiz.categoryId] ?? quiz.categoryId,
            creatorName: quiz.ownerName,
            status: managedStatus(quiz.status),
            challenges: challenges,
            reports: quiz.reportCount,
            questions: quiz.questions.map {
                ManagedQuestion(id: $0.id, text: $0.text, options: $0.options, correctIndex: $0.correctIndex)
            }
        )
    }

    // MARK: Challenges

    func fetchChallenges() async throws -> [ManagedChallenge] {
        try await ServiceError.wrap {
            let snapshot = try await challenges.getDocuments()
            return FirestoreCoding.decodeAll(Challenge.self, from: snapshot)
                .filter { $0.status != .draft && $0.status != .removed }
                .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
                .map(Self.managed)
        }
    }

    func fetchChallenge(id: String) async throws -> ManagedChallenge {
        try await ServiceError.wrap {
            guard let challenge = try FirestoreCoding.decode(Challenge.self, from: try await challenges.document(id).getDocument())
            else { throw ServiceError.notFound }
            return Self.managed(challenge)
        }
    }

    /// Admins may only change a challenge's status to "removed" (see firestore.rules).
    func deleteChallenge(id: String) async throws {
        try await ServiceError.wrap {
            try await challenges.document(id).updateData(["status": "removed"])
        }
        lastActions[id] = "removed"
    }

    private static func managed(_ challenge: Challenge) -> ManagedChallenge {
        let state: ChallengeState
        if challenge.reportCount > 0 {
            state = .reported
        } else if challenge.status == .live {
            state = .live
        } else {
            state = .waiting
        }
        return ManagedChallenge(
            id: challenge.id,
            name: challenge.name,
            hostName: challenge.hostName,
            quizID: challenge.quizId,
            quizTitle: challenge.quizTitle,
            visibility: challenge.visibility == .public ? .publicChallenge : .privateChallenge,
            state: state,
            joinCode: challenge.joinCode ?? "—",
            players: challenge.playerCount
        )
    }

    // MARK: Categories

    func fetchCategories() async throws -> [ManagedCategory] {
        try await ServiceError.wrap {
            var result: [ManagedCategory] = []
            for category in try await categoryService.categories() {
                result.append(await managed(category))
            }
            return result
        }
    }

    func fetchCategory(id: String) async throws -> ManagedCategory {
        try await ServiceError.wrap {
            guard let category = try await categoryService.categories().first(where: { $0.id == id })
            else { throw ServiceError.notFound }
            return await managed(category)
        }
    }

    func saveCategory(_ category: ManagedCategory) async throws {
        let existing = try await ServiceError.wrap { try await categoryService.categories() }
        let nameTaken = existing.contains {
            $0.id != category.id && $0.name.localizedCaseInsensitiveCompare(category.name) == .orderedSame
        }
        if nameTaken { throw AdminContentError.duplicateName }

        let saved = QuizCategory(
            id: category.id,
            name: category.name,
            description: category.descriptionText,
            isVisible: category.isVisibleToCreators,
            // The Bahrain flag is not on the screen, so an edit keeps what was there.
            isBahrain: existing.first(where: { $0.id == category.id })?.isBahrain ?? false
        )
        _ = try await categoryService.save(saved)
    }

    func deleteCategory(id: String) async throws {
        try await categoryService.delete(id: id)
    }

    private func managed(_ category: QuizCategory) async -> ManagedCategory {
        let quizCount = (try? await categoryService.quizCount(inCategory: category.id)) ?? 0
        let live = (try? await challenges
            .whereField("categoryId", isEqualTo: category.id)
            .whereField("status", isEqualTo: "live")
            .count.getAggregation(source: .server).count.intValue) ?? 0
        return ManagedCategory(
            id: category.id,
            name: category.name,
            descriptionText: category.description,
            isVisibleToCreators: category.isVisible,
            quizCount: quizCount,
            liveChallengeCount: live
        )
    }

    // MARK: Reports

    /// The schema keeps one document per report. The list shows one row per reported item,
    /// so several players reporting the same thing become "Reported by 3 players".
    func fetchReports() async throws -> [ManagedReport] {
        try await ServiceError.wrap {
            let all = FirestoreCoding.decodeAll(Report.self, from: try await reports.getDocuments())
            return groupedReports(all)
        }
    }

    func openReportCount() async throws -> Int {
        try await ServiceError.wrap {
            let snapshot = try await reports.whereField("status", isEqualTo: "open").getDocuments()
            let open = FirestoreCoding.decodeAll(Report.self, from: snapshot)
            return Set(open.map { ReportGroup(type: $0.targetType, targetId: $0.targetId, source: $0.source, status: .open) }).count
        }
    }

    /// Same players as the Users screen, counted on the server.
    func playerCount() async throws -> Int {
        try await ServiceError.wrap {
            try await users.whereField("role", isEqualTo: "player").count.getAggregation(source: .server).count.intValue
        }
    }

    /// Same challenges as the ones marked "Live" in the Challenges screen (a reported one shows "Reported" there).
    func liveChallengeCount() async throws -> Int {
        try await ServiceError.wrap {
            try await challenges
                .whereField("status", isEqualTo: "live")
                .whereField("reportCount", isEqualTo: 0)
                .count.getAggregation(source: .server).count.intValue
        }
    }

    func fetchReport(id: String) async throws -> ManagedReport {
        guard var report = try await fetchReports().first(where: { $0.id == id }) else { throw ServiceError.notFound }
        // The switch is ON when the creator's message exists.
        if Self.canNotifyCreator(report), let creatorID = await creatorID(of: report) {
            let snapshot = try? await noticeDocument(for: report, creatorID: creatorID).getDocument()
            report.notifyCreator = snapshot?.exists ?? false
        }
        return report
    }

    /// Switch ON: the creator gets "Your <name> has been changed or removed by the admins." in
    /// Warning Messages. Switch OFF: that message is deleted again. Only for quizzes and challenges.
    func setReportNotifiesCreator(id: String, notify: Bool) async throws {
        guard let adminID = Auth.auth().currentUser?.uid else { throw ServiceError.permissionDenied }
        guard let report = try await fetchReports().first(where: { $0.id == id }), Self.canNotifyCreator(report),
              let creatorID = await creatorID(of: report) else { return }

        let document = noticeDocument(for: report, creatorID: creatorID)
        _ = try await ServiceError.wrap {
            if notify {
                // Already sent? Then there is nothing to do.
                if try await document.getDocument().exists { return }
                try await document.setData([
                    "kind": "moderation",
                    "title": "A message from the admins",
                    "message": "Your “\(report.title)” has been changed or removed by the admins.",
                    "adminId": adminID,
                    "isRead": false,
                    "createdAt": FieldValue.serverTimestamp()
                ])
            } else {
                try await document.delete()
            }
        }
    }

    /// Only reported quizzes and challenges can tell their creator. (Questions and players can't.)
    private static func canNotifyCreator(_ report: ManagedReport) -> Bool {
        report.targetKind == .quiz || report.targetKind == .challenge
    }

    /// users/{creator}/warnings/admin-note-quiz-{id}: always the same id, so it can be found and deleted again.
    private func noticeDocument(for report: ManagedReport, creatorID: String) -> DocumentReference {
        let kind = report.targetKind == .quiz ? "quiz" : "challenge"
        return users.document(creatorID).collection("warnings").document("admin-note-\(kind)-\(report.targetID)")
    }

    private func creatorID(of report: ManagedReport) async -> String? {
        switch report.targetKind {
        case .quiz:
            return try? await quizzes.document(report.targetID).getDocument().data()?["ownerId"] as? String
        case .challenge:
            return try? await challenges.document(report.targetID).getDocument().data()?["hostId"] as? String
        case .question, .user:
            return nil
        }
    }

    /// Resolves every open report about the same item together, and clears its "reported" count.
    func resolveReport(id: String) async throws {
        guard let adminID = Auth.auth().currentUser?.uid else { throw ServiceError.permissionDenied }
        let report = try await fetchReport(id: id)
        let wantedType = Self.targetType(report.targetKind)
        let actionKey = (report.targetKind == .question ? report.quizID : nil) ?? report.targetID
        let action = lastActions[actionKey] ?? "kept"

        try await ServiceError.wrap {
            let snapshot = try await reports
                .whereField("targetId", isEqualTo: report.targetID)
                .whereField("status", isEqualTo: "open")
                .getDocuments()
            let open = snapshot.documents.filter { ($0.data()["targetType"] as? String) == wantedType.rawValue }

            let batch = db.batch()
            for document in open {
                batch.updateData([
                    "status": "resolved",
                    "resolution": action,
                    "resolvedBy": adminID,
                    "resolvedAt": FieldValue.serverTimestamp()
                ], forDocument: document.reference)
            }
            // Quizzes and players can be reset by an admin. (Challenges can't: the rules only let an admin remove them.)
            switch report.targetKind {
            case .quiz:      batch.updateData(["reportCount": 0], forDocument: quizzes.document(report.targetID))
            case .question:  if let quizID = report.quizID { batch.updateData(["reportCount": 0], forDocument: quizzes.document(quizID)) }
            case .user:      batch.updateData(["reportCount": 0], forDocument: users.document(report.targetID))
            case .challenge: break
            }
            try await batch.commit()
        }
        lastActions[actionKey] = nil

    }

    /// Used by the PLAYER side (hold to report). One document per player report.
    func submitReport(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, reason: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw ServiceError.permissionDenied }
        let report = Report(
            id: "",
            targetType: Self.targetType(targetKind),
            targetId: targetID,
            quizId: targetKind == .question ? quizID : nil,
            targetTitle: title,
            reason: reason,
            source: .player,
            reporterId: uid
        )
        try await reportService.submit(report)
    }

    /// The WORD FILTER. The free plan has no server, so it runs on the device of whoever saved the content.
    func checkContent(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, texts: [String]) async throws -> Bool {
        let isOn = UserDefaults.standard.object(forKey: AdminPreferenceKey.wordFilterReports) as? Bool ?? true
        guard isOn, let uid = Auth.auth().currentUser?.uid else { return false }
        let filter = WordFilter(words: WordFilterStore.shared.words)
        guard filter.containsBadWord(inAny: texts) else { return false }

        // One automatic report per thing. (Players can't read reports, so then a second one may be made.)
        let type = Self.targetType(targetKind)
        if let open = try? await reports.whereField("targetId", isEqualTo: targetID)
            .whereField("status", isEqualTo: "open").getDocuments(),
           open.documents.contains(where: {
               ($0.data()["source"] as? String) == "ai" && ($0.data()["targetType"] as? String) == type.rawValue
           }) {
            return true
        }

        let report = Report(
            id: "",
            targetType: type,
            targetId: targetID,
            quizId: targetKind == .question ? quizID : nil,
            targetTitle: title,
            reason: "offensive word",
            source: .ai,
            reporterId: uid
        )
        try await reportService.submit(report)
        return true
    }

    // MARK: Report helpers

    private struct ReportGroup: Hashable {
        let type: Report.TargetType
        let targetId: String
        let source: Report.Source
        let status: Report.Status
    }

    private func groupedReports(_ all: [Report]) -> [ManagedReport] {
        let groups = Dictionary(grouping: all) {
            ReportGroup(type: $0.targetType, targetId: $0.targetId, source: $0.source, status: $0.status)
        }
        return groups.values
            .map { documents -> (newest: Date, report: ManagedReport) in
                let sorted = documents.sorted { ($0.createdAt ?? .distantPast, $0.id) < ($1.createdAt ?? .distantPast, $1.id) }
                let first = sorted[0]
                let report = ManagedReport(
                    id: first.id,
                    targetKind: Self.kind(first.targetType),
                    targetID: first.targetId,
                    quizID: sorted.compactMap(\.quizId).first,
                    title: first.targetTitle,
                    reason: first.reason.lowercased(),
                    note: first.reason,
                    source: first.source == .ai ? .wordFilter : .players,
                    playerCount: first.source == .ai ? 0 : sorted.count,
                    isResolved: first.status == .resolved,
                    notifyCreator: false
                )
                return (sorted.last?.createdAt ?? .distantPast, report)
            }
            .sorted { $0.newest > $1.newest }
            .map(\.report)
    }

    private static func kind(_ type: Report.TargetType) -> ReportTargetKind {
        switch type {
        case .quiz:      return .quiz
        case .question:  return .question
        case .challenge: return .challenge
        case .user:      return .user
        }
    }

    private static func targetType(_ kind: ReportTargetKind) -> Report.TargetType {
        switch kind {
        case .quiz:      return .quiz
        case .question:  return .question
        case .challenge: return .challenge
        case .user:      return .user
        }
    }
}


/// Reasons an admin edit can't be saved.
nonisolated enum AdminEditError: LocalizedError {
    case unknownCategory

    var errorDescription: String? {
        switch self {
        case .unknownCategory: "That category doesn't exist. Type the name of an existing category."
        }
    }
}
