//
//  AdminContentService.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation

protocol AdminContentService: ReportSubmissionService {
    // Users
    func fetchUsers() async throws -> [ManagedUser]
    func fetchUser(id: String) async throws -> ManagedUser
    func sendWarning(userID: String, message: String) async throws
    /// Suspends or unsuspends the player. Either way the player gets a message. A suspended player can't
    /// play or create quizzes until an admin unsuspends them. `reason` is optional and is added to the message.
    func setUserSuspended(userID: String, suspended: Bool, reason: String?) async throws
    /// Removes the account for good and sends the player an email about it. `reason` is optional.
    func removeUser(userID: String, reason: String?) async throws

    // Quizzes (questions live inside their quiz, so adding / editing / deleting a question = updateQuiz)
    func fetchQuizzes() async throws -> [ManagedQuiz]
    func fetchQuiz(id: String) async throws -> ManagedQuiz
    func updateQuiz(_ quiz: ManagedQuiz) async throws
    /// Marks the quiz as removed (it still shows under the "Removed" filter).
    func deleteQuiz(id: String) async throws

    // Challenges
    func fetchChallenges() async throws -> [ManagedChallenge]
    func fetchChallenge(id: String) async throws -> ManagedChallenge
    func deleteChallenge(id: String) async throws

    // Categories
    func fetchCategories() async throws -> [ManagedCategory]
    func fetchCategory(id: String) async throws -> ManagedCategory
    /// Adds the category, or updates it if the id already exists. Throws .duplicateName if another category has the same name.
    func saveCategory(_ category: ManagedCategory) async throws
    func deleteCategory(id: String) async throws

    // Reports
    func fetchReports() async throws -> [ManagedReport]
    func fetchReport(id: String) async throws -> ManagedReport
    /// How many reports are still open (one per reported item). The dashboard asks for this often,
    /// so the real version reads only the open reports.
    func openReportCount() async throws -> Int
    /// The number of players in the Users screen.
    func playerCount() async throws -> Int
    /// The number of challenges in the Challenges screen that have the word "Live" next to them.
    func liveChallengeCount() async throws -> Int
    /// Moves the report from "Open" to "Resolved".
    func resolveReport(id: String) async throws
    func setReportNotifiesCreator(id: String, notify: Bool) async throws
    /// Used by the PLAYER side when someone reports a question, quiz, challenge or player
    /// (after choosing a reason in ReportReasonSheet). If the same thing was already reported
    /// for the same reason, the number of players goes up instead of making a second report.
    func submitReport(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, reason: String) async throws
    /// The WORD FILTER. Call it after a quiz, question, challenge or username is saved or edited. If one of
    /// the texts has a word from the bad words list, an automatic report is sent to the admin
    /// (source: word filter). Returns true if something was found. Does nothing when the admin turned the
    /// word filter off in Settings. (Quiz edits made on the admin side are checked automatically.)
    func checkContent(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, texts: [String]) async throws -> Bool
}

extension AdminContentService {
    func openReportCount() async throws -> Int {
        try await fetchReports().filter { !$0.isResolved }.count
    }

    func playerCount() async throws -> Int {
        try await fetchUsers().count
    }

    func liveChallengeCount() async throws -> Int {
        try await fetchChallenges().filter { $0.state == .live }.count
    }

    func setUserSuspended(userID: String, suspended: Bool) async throws {
        try await setUserSuspended(userID: userID, suspended: suspended, reason: nil)
    }

    func removeUser(userID: String) async throws {
        try await removeUser(userID: userID, reason: nil)
    }
}

// MARK: - Demo implementation

/// Remembers every change while the app is running: suspend a user, edit a quiz, add a question...
/// and the other screens show it.
actor MockAdminContentService: AdminContentService, UserNoticeService {
    /// One shared copy, so a suspension made on the admin side is seen on the player side (demo only).
    static let shared = MockAdminContentService()

    /// Gives the bad words list to the word filter (the demo reads the list the app keeps in memory).
    private let badWords: @Sendable () async -> [String]

    init(badWords: @escaping @Sendable () async -> [String] = { await MainActor.run { WordFilterStore.shared.words } }) {
        self.badWords = badWords
    }

    private var users = MockContentData.users
    private var quizzes = MockContentData.quizzes
    private var challenges = MockContentData.challenges
    private var categories = MockContentData.categories
    private var reports = MockContentData.reports
    private var notices: [UserNotice] = []

    // MARK: Users

    func fetchUsers() async throws -> [ManagedUser] {
        try await pause()
        return users
    }

    func fetchUser(id: String) async throws -> ManagedUser {
        try await pause()
        guard let user = users.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return user
    }

    func sendWarning(userID: String, message: String) async throws {
        try await pause()
        guard let user = users.first(where: { $0.id == userID }) else { throw AdminContentError.notFound }
        let text = NoticeText.warning(message)
        addNotice(to: user, kind: .warning, channel: .inApp, title: text.title, message: text.message)
    }

    func setUserSuspended(userID: String, suspended: Bool, reason: String?) async throws {
        try await pause()
        guard let index = users.firstIndex(where: { $0.id == userID }) else { throw AdminContentError.notFound }
        users[index].status = suspended ? .suspended : .active

        let text = suspended ? NoticeText.suspended(reason: reason) : NoticeText.unsuspended()
        addNotice(
            to: users[index],
            kind: suspended ? .suspended : .unsuspended,
            channel: .inApp,
            title: text.title,
            message: text.message
        )
    }

    func removeUser(userID: String, reason: String?) async throws {
        try await pause()
        guard let user = users.first(where: { $0.id == userID }) else { throw AdminContentError.notFound }
        // The account is gone, so the message goes by email.
        let text = NoticeText.accountRemoved(reason: reason)
        addNotice(to: user, kind: .accountRemoved, channel: .email, title: text.title, message: text.message)
        users.removeAll { $0.id == userID }
    }

    // MARK: Messages for players (UserNoticeService)

    func fetchNotices(userID: String) async throws -> [UserNotice] {
        try await pause()
        return notices
            .filter { $0.userID == userID && $0.channel == .inApp }
            .sorted { $0.date > $1.date }
    }

    func markNoticeRead(id: String) async throws {
        guard let index = notices.firstIndex(where: { $0.id == id }) else { return }
        notices[index].isRead = true
    }

    func fetchAccountStatus(userID: String) async throws -> AccountStatus {
        try await pause()
        guard let user = users.first(where: { $0.id == userID }) else { return .removed }
        if case .suspended = user.status { return .suspended }
        return .active
    }

    private func addNotice(to user: ManagedUser, kind: UserNoticeKind, channel: NoticeChannel, title: String, message: String) {
        notices.append(UserNotice(
            id: UUID().uuidString, userID: user.id, userEmail: user.email,
            kind: kind, channel: channel, title: title, message: message,
            date: Date(), isRead: false
        ))
    }

    // MARK: Quizzes

    func fetchQuizzes() async throws -> [ManagedQuiz] {
        try await pause()
        return quizzes
    }

    func fetchQuiz(id: String) async throws -> ManagedQuiz {
        try await pause()
        guard let quiz = quizzes.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return quiz
    }

    func updateQuiz(_ quiz: ManagedQuiz) async throws {
        try await pause()
        guard let index = quizzes.firstIndex(where: { $0.id == quiz.id }) else { throw AdminContentError.notFound }
        let previous = quizzes[index]
        quizzes[index] = quiz

        // Saved or edited: the word filter looks at what is new or changed.
        await checkForBadWords(in: quiz, comparedTo: previous)
    }

    func deleteQuiz(id: String) async throws {
        try await pause()
        guard let index = quizzes.firstIndex(where: { $0.id == id }) else { throw AdminContentError.notFound }
        quizzes[index].status = .removed
    }

    // MARK: Challenges

    func fetchChallenges() async throws -> [ManagedChallenge] {
        try await pause()
        return challenges
    }

    func fetchChallenge(id: String) async throws -> ManagedChallenge {
        try await pause()
        guard let challenge = challenges.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return challenge
    }

    func deleteChallenge(id: String) async throws {
        try await pause()
        guard challenges.contains(where: { $0.id == id }) else { throw AdminContentError.notFound }
        challenges.removeAll { $0.id == id }
    }

    // MARK: Categories

    func fetchCategories() async throws -> [ManagedCategory] {
        try await pause()
        return categories
    }

    func fetchCategory(id: String) async throws -> ManagedCategory {
        try await pause()
        guard let category = categories.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return category
    }

    func saveCategory(_ category: ManagedCategory) async throws {
        try await pause()
        let nameTaken = categories.contains {
            $0.id != category.id && $0.name.localizedCaseInsensitiveCompare(category.name) == .orderedSame
        }
        if nameTaken { throw AdminContentError.duplicateName }

        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        } else {
            categories.append(category)
        }
    }

    func deleteCategory(id: String) async throws {
        try await pause()
        guard categories.contains(where: { $0.id == id }) else { throw AdminContentError.notFound }
        categories.removeAll { $0.id == id }
    }

    // MARK: Reports

    func fetchReports() async throws -> [ManagedReport] {
        try await pause()
        return reports
    }

    func fetchReport(id: String) async throws -> ManagedReport {
        try await pause()
        guard let report = reports.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return report
    }

    func resolveReport(id: String) async throws {
        try await pause()
        guard let index = reports.firstIndex(where: { $0.id == id }) else { throw AdminContentError.notFound }
        reports[index].isResolved = true
    }

    func setReportNotifiesCreator(id: String, notify: Bool) async throws {
        guard let index = reports.firstIndex(where: { $0.id == id }) else { throw AdminContentError.notFound }
        reports[index].notifyCreator = notify

        // Demo: the same message the real version sends (only quizzes and challenges).
        let report = reports[index]
        guard report.targetKind == .quiz || report.targetKind == .challenge else { return }
        let noticeID = "admin-note-\(report.targetKind == .quiz ? "quiz" : "challenge")-\(report.targetID)"
        notices.removeAll { $0.id == noticeID }
        if notify {
            notices.append(UserNotice(
                id: noticeID, userID: "player-001", userEmail: "player@apollio.com",
                kind: .warning, channel: .inApp, title: "A message from the admins",
                message: "Your “\(report.title)” has been changed or removed by the admins.",
                date: Date(), isRead: false
            ))
        }
    }

    func submitReport(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, reason: String) async throws {
        try await pause()
        let shortReason = reason.lowercased()

        if let index = reports.firstIndex(where: {
            !$0.isResolved && $0.source == .players && $0.targetKind == targetKind && $0.targetID == targetID && $0.reason == shortReason
        }) {
            reports[index].playerCount += 1
        } else {
            reports.append(ManagedReport(
                id: UUID().uuidString, targetKind: targetKind, targetID: targetID, quizID: quizID,
                title: title, reason: shortReason, note: reason, source: .players,
                playerCount: 1, isResolved: false, notifyCreator: false
            ))
        }
    }

    // MARK: Word filter

    /// Settings → Moderation → "Let the word filter report offensive words" (on unless the admin turned it off).
    private var wordFilterIsOn: Bool {
        UserDefaults.standard.object(forKey: AdminPreferenceKey.wordFilterReports) as? Bool ?? true
    }

    func checkContent(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, texts: [String]) async throws -> Bool {
        guard wordFilterIsOn else { return false }
        let filter = WordFilter(words: await badWords())
        guard filter.containsBadWord(inAny: texts) else { return false }

        addWordFilterReport(kind: targetKind, targetID: targetID, quizID: quizID, title: title)
        return true
    }

    /// Looks at the quiz title and category, and at every question that is new or was changed.
    private func checkForBadWords(in quiz: ManagedQuiz, comparedTo previous: ManagedQuiz) async {
        guard wordFilterIsOn else { return }
        let filter = WordFilter(words: await badWords())
        guard !filter.isEmpty else { return }

        if quiz.title != previous.title || quiz.category != previous.category,
           filter.containsBadWord(inAny: [quiz.title, quiz.category]) {
            addWordFilterReport(kind: .quiz, targetID: quiz.id, quizID: nil, title: quiz.title)
        }

        for question in quiz.questions {
            if let old = previous.questions.first(where: { $0.id == question.id }),
               old.text == question.text, old.options == question.options {
                continue      // not changed
            }
            if filter.containsBadWord(inAny: [question.text] + question.options) {
                addWordFilterReport(kind: .question, targetID: question.id, quizID: quiz.id, title: question.text)
            }
        }
    }

    /// One automatic report per thing: if one is already open for it, no second one is made.
    private func addWordFilterReport(kind: ReportTargetKind, targetID: String, quizID: String?, title: String) {
        let alreadyOpen = reports.contains {
            !$0.isResolved && $0.source == .wordFilter && $0.targetKind == kind && $0.targetID == targetID
        }
        guard !alreadyOpen else { return }

        reports.append(ManagedReport(
            id: UUID().uuidString, targetKind: kind, targetID: targetID, quizID: quizID,
            title: title, reason: "offensive word", note: "A word from the bad words list was found",
            source: .wordFilter, playerCount: 0, isResolved: false, notifyCreator: false
        ))
    }

    private func pause() async throws {
        try await Task.sleep(for: .milliseconds(300))
    }
}

// MARK: - Demo data (names and quizzes come from the Figma screens)

private nonisolated enum MockContentData {
    private static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
    }

    static let users: [ManagedUser] = [
        ManagedUser(id: "u1", name: "Sarah A.", username: "sarah_q", email: "sarah@example.com",
                    status: .active, level: 12, challengesMade: 9, reports: 0, joined: date(2023, 11, 3)),
        ManagedUser(id: "u2", name: "Yousif K.", username: "yk_trivia", email: "yousif@example.com",
                    status: .suspended, level: 5, challengesMade: 2, reports: 3, joined: date(2024, 5, 21)),
        ManagedUser(id: "u3", name: "Noor H.", username: "noorh", email: "noor@example.com",
                    status: .active, level: 7, challengesMade: 4, reports: 0, joined: date(2024, 2, 12)),
        ManagedUser(id: "player-001", name: "Alex Kareem", username: "alexk", email: "player@apollio.com",
                    status: .active, level: 4, challengesMade: 2, reports: 0, joined: date(2024, 9, 14)),
        ManagedUser(id: "u4", name: "Ali M.", username: "ali_m", email: "ali@example.com",
                    status: .active, level: 3, challengesMade: 1, reports: 2, joined: date(2024, 8, 9))
    ]

    static let challenges: [ManagedChallenge] = [
        ManagedChallenge(id: "c1", name: "Bahrain Landmarks Night", hostName: "Noor H.", quizID: "q1",
                         quizTitle: "Bahrain Landmarks", visibility: .publicChallenge, state: .waiting,
                         joinCode: "BH4L7N", players: 12),
        ManagedChallenge(id: "c2", name: "IT8108 Revision", hostName: "Sarah A.", quizID: "q2",
                         quizTitle: "Intro to OOP", visibility: .privateChallenge, state: .waiting,
                         joinCode: "IT81R2", players: 8),
        ManagedChallenge(id: "c3", name: "Football Friday", hostName: "Ali M.", quizID: "q4",
                         quizTitle: "Football Basics", visibility: .publicChallenge, state: .live,
                         joinCode: "FB5F9D", players: 15),
        ManagedChallenge(id: "c4", name: "Late Night Trivia", hostName: "Yousif K.", quizID: "q5",
                         quizTitle: "Meme Quiz", visibility: .privateChallenge, state: .reported,
                         joinCode: "K7P2Q9", players: 6)
    ]

    static let categories: [ManagedCategory] = [
        ManagedCategory(id: "cat1", name: "General Knowledge", descriptionText: "Everyday trivia from many topics",
                        isVisibleToCreators: true, quizCount: 24, liveChallengeCount: 6),
        ManagedCategory(id: "cat2", name: "Bahrain Culture & History", descriptionText: "Quizzes about Bahrain and its past",
                        isVisibleToCreators: true, quizCount: 18, liveChallengeCount: 5),
        ManagedCategory(id: "cat3", name: "University Subjects", descriptionText: "Revision quizzes for university courses",
                        isVisibleToCreators: true, quizCount: 15, liveChallengeCount: 3),
        ManagedCategory(id: "cat4", name: "Sports", descriptionText: "Quizzes about sports and games",
                        isVisibleToCreators: true, quizCount: 9, liveChallengeCount: 0),
        ManagedCategory(id: "cat5", name: "Entertainment", descriptionText: "Movies, music, memes and more",
                        isVisibleToCreators: true, quizCount: 11, liveChallengeCount: 2),
        ManagedCategory(id: "cat6", name: "Language", descriptionText: "Vocabulary and grammar quizzes",
                        isVisibleToCreators: true, quizCount: 7, liveChallengeCount: 1)
    ]

    static let reports: [ManagedReport] = [
        ManagedReport(id: "r1", targetKind: .question, targetID: "q1-1", quizID: "q1",
                      title: "Which Bahrain fort is a UNESCO site?", reason: "wrong answer",
                      note: "Answer may be wrong", source: .players, playerCount: 2,
                      isResolved: false, notifyCreator: false),
        ManagedReport(id: "r2", targetKind: .quiz, targetID: "q5", quizID: nil,
                      title: "Meme Quiz", reason: "offensive content",
                      note: "Contains offensive content", source: .players, playerCount: 1,
                      isResolved: false, notifyCreator: false),
        ManagedReport(id: "r3", targetKind: .question, targetID: "q1-3", quizID: "q1",
                      title: "What is Bahrain's Capital?", reason: "offensive word",
                      note: "A word from the bad words list was found", source: .wordFilter, playerCount: 0,
                      isResolved: false, notifyCreator: false),
        ManagedReport(id: "r4", targetKind: .challenge, targetID: "c4", quizID: nil,
                      title: "Late Night Trivia", reason: "inappropriate title",
                      note: "The title may be inappropriate", source: .players, playerCount: 3,
                      isResolved: false, notifyCreator: false),
        ManagedReport(id: "r5", targetKind: .user, targetID: "u2", quizID: nil,
                      title: "Yousif K.", reason: "harassment or bullying",
                      note: "Harassment or bullying", source: .players, playerCount: 2,
                      isResolved: false, notifyCreator: false)
    ]

    static let quizzes: [ManagedQuiz] = [
        ManagedQuiz(
            id: "q1", title: "Bahrain Landmarks", category: "Bahrain Culture", creatorName: "Noor H.",
            status: .published, challenges: 3, reports: 0,
            questions: [
                ManagedQuestion(id: "q1-1", text: "Which Bahrain fort is a UNESCO site?",
                             options: ["Riffa Fort", "Qal'at al-Bahrain", "Arad Fort", "Bu Maher Fort"], correctIndex: 1),
                ManagedQuestion(id: "q1-2", text: "Where is the Tree of Life?",
                             options: ["Sakhir Desert", "Muharraq", "Isa Town", "Sitra"], correctIndex: 0),
                ManagedQuestion(id: "q1-3", text: "What is Bahrain's Capital?",
                             options: ["Riffa", "Manama", "Muharraq", "Hamad Town"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q2", title: "Intro to OOP", category: "University", creatorName: "Sarah A.",
            status: .published, challenges: 5, reports: 0,
            questions: [
                ManagedQuestion(id: "q2-1", text: "What does OOP stand for?",
                             options: ["Object-Oriented Programming", "Ordered Output Process", "Open Online Platform"], correctIndex: 0),
                ManagedQuestion(id: "q2-2", text: "Which keyword makes a class inherit from another in Swift?",
                             options: ["extends", "inherits", "A colon after the class name", "implements"], correctIndex: 2)
            ]
        ),
        ManagedQuiz(
            id: "q3", title: "Gulf Capitals", category: "General Knowledge", creatorName: "Huda S.",
            status: .published, challenges: 2, reports: 0,
            questions: [
                ManagedQuestion(id: "q3-1", text: "What is the capital of Qatar?",
                             options: ["Doha", "Muscat", "Abu Dhabi"], correctIndex: 0),
                ManagedQuestion(id: "q3-2", text: "What is the capital of Oman?",
                             options: ["Kuwait City", "Muscat", "Riyadh"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q4", title: "Football Basics", category: "Sports", creatorName: "Ali M.",
            status: .published, challenges: 1, reports: 0,
            questions: [
                ManagedQuestion(id: "q4-1", text: "How many players are on the pitch for one team?",
                             options: ["9", "10", "11", "12"], correctIndex: 2),
                ManagedQuestion(id: "q4-2", text: "How long is a standard football match?",
                             options: ["60 minutes", "90 minutes", "120 minutes"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q5", title: "Meme Quiz", category: "Entertainment", creatorName: "Yousif K.",
            status: .published, challenges: 1, reports: 4,
            questions: [
                ManagedQuestion(id: "q5-1", text: "Which dog is the face of a famous meme?",
                             options: ["Doge", "Rex", "Buddy"], correctIndex: 0),
                ManagedQuestion(id: "q5-2", text: "What is a \"rickroll\"?",
                             options: ["A dance", "A surprise music video link", "A card game"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q6", title: "Old Trivia Night", category: "General Knowledge", creatorName: "Sarah A.",
            status: .removed, challenges: 0, reports: 2,
            questions: [
                ManagedQuestion(id: "q6-1", text: "How many continents are there?",
                             options: ["5", "6", "7"], correctIndex: 2)
            ]
        )
    ]
}
