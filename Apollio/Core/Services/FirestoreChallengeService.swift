//
//  FirestoreChallengeService.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation
import FirebaseFirestore

/// ChallengeService backed by Firestore:
///   challenges/{id}      the challenge (never the question list or answers)
///   joinCodes/{code}     { challengeId, hostId } — keeps 6-digit join codes unique
/// Lists use one-time reads and are sorted in the app, so no composite indexes are needed.
final class FirestoreChallengeService: ChallengeService {
    private let db = Firestore.firestore()
    private var challenges: CollectionReference { db.collection("challenges") }
    private var joinCodes: CollectionReference { db.collection("joinCodes") }

    func newChallengeID() -> String {
        challenges.document().documentID
    }

    func challenge(id: String) async throws -> Challenge? {
        try await ServiceError.wrap {
            try FirestoreCoding.decode(Challenge.self, from: try await challenges.document(id).getDocument())
        }
    }

    func challenges(hostedBy hostId: String) async throws -> [Challenge] {
        try await ServiceError.wrap {
            let snapshot = try await challenges.whereField("hostId", isEqualTo: hostId).getDocuments()
            return FirestoreCoding.decodeAll(Challenge.self, from: snapshot)
                .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
        }
    }

    func challengeCount(hostedBy hostId: String) async throws -> Int {
        try await ServiceError.wrap {
            let query = challenges.whereField("hostId", isEqualTo: hostId)
            return try await query.count.getAggregation(source: .server).count.intValue
        }
    }

    func updateHostName(_ name: String, hostedBy hostId: String) async throws {
        try await ServiceError.wrap {
            let hosted = try await challenges.whereField("hostId", isEqualTo: hostId).getDocuments(source: .server).documents
            // Challenges an admin removed can't be changed.
            let outdated = hosted.filter { $0.get("hostName") as? String != name && $0.get("status") as? String != Challenge.Status.removed.rawValue }
            try await FirestoreCoding.update(outdated.map(\.reference), with: ["hostName": name], in: db)
        }
    }

    func saveDraft(_ challenge: Challenge) async throws -> Challenge {
        guard challenge.isNew || challenge.status == .draft else { throw ServiceError.permissionDenied }
        var saved = challenge
        saved.status = .draft
        try await ServiceError.wrap {
            let reference = challenges.document(challenge.id)
            if challenge.isNew {
                try await reference.setData(try Self.newDocument(for: saved))
            } else {
                try await reference.updateData(Self.settings(of: saved))
            }
        }
        saved.createdAt = saved.createdAt ?? .now
        return saved
    }

    func openLobby(_ challenge: Challenge) async throws -> Challenge {
        // Already open (e.g. reopened from My Challenges): nothing to save.
        if challenge.status == .waiting, challenge.joinCode != nil { return challenge }
        guard challenge.isNew || challenge.status == .draft else { throw ServiceError.permissionDenied }

        return try await ServiceError.wrap {
            for _ in 0..<5 {
                let code = CodeGenerator.joinCode()
                var opened = challenge
                opened.status = .waiting
                opened.joinCode = code

                var data = challenge.isNew ? try Self.newDocument(for: opened) : Self.settings(of: opened)
                data["status"] = Challenge.Status.waiting.rawValue
                data["joinCode"] = code

                // The code and the challenge are written in one transaction, so a
                // code is never reserved without its challenge, or the reverse.
                let claimed = try await FirestoreReservation.claim(
                    joinCodes.document(code),
                    data: ["challengeId": challenge.id, "hostId": challenge.hostId],
                    with: [.init(reference: challenges.document(challenge.id), data: data, merge: !challenge.isNew)],
                    in: db
                )
                if claimed {
                    opened.createdAt = opened.createdAt ?? .now
                    return opened
                }
            }
            throw ServiceError.codeUnavailable
        }
    }

    func delete(_ challenge: Challenge) async throws {
        // Try again if a player joins or leaves, or the game moves on, while deleting.
        for attempt in 1...3 {
            do {
                return try await ServiceError.wrap { try await deleteOnce(challenge.id) }
            } catch ServiceError.outOfDate where attempt < 3 {
                continue
            }
        }
    }

    /// Firestore doesn't delete subcollections with their document, so this finds the players and
    /// answers and deletes them with the challenge in one transaction: all of it or nothing.
    private func deleteOnce(_ challengeId: String) async throws {
        let reference = challenges.document(challengeId)
        guard var current = try FirestoreCoding.decode(Challenge.self, from: try await reference.getDocument(source: .server)) else {
            return  // Already deleted.
        }
        guard Challenge.deletableStatuses.contains(current.status) else { throw ServiceError.outOfDate }
        // No new answers while they're being collected.
        if current.status == .live, current.answersOpen {
            current = try await closeQuestion(current.currentQuestionIndex, in: challengeId)
        }

        var related = try await reference.collection("players").getDocuments(source: .server).documents.map(\.reference)
        if current.status == .live {
            related += try await reference.collection("answers").getDocuments(source: .server).documents.map(\.reference)
        }
        if let code = current.joinCode { related.append(joinCodes.document(code)) }

        try await LiveTransaction.delete(reference, with: related, ifStatus: current.status.rawValue,
                                         playerCount: current.playerCount, in: db)
    }

    // MARK: Lobby (Feature 3)

    func updates(of challengeId: String) -> AsyncThrowingStream<Challenge, Error> {
        listen(to: challenges.document(challengeId)) { snapshot in
            guard let challenge = try FirestoreCoding.decode(Challenge.self, from: snapshot) else {
                throw ServiceError.notFound
            }
            return challenge
        }
    }

    func players(in challengeId: String) -> AsyncThrowingStream<[ChallengePlayer], Error> {
        AsyncThrowingStream { continuation in
            let registration = challenges.document(challengeId).collection("players")
                .addSnapshotListener { snapshot, error in
                    if let error { return continuation.finish(throwing: ServiceError(error)) }
                    guard let snapshot else { return }
                    let players = FirestoreCoding.decodeAll(ChallengePlayer.self, from: snapshot)
                        .sorted { ($0.joinedAt ?? .distantFuture) < ($1.joinedAt ?? .distantFuture) }
                    continuation.yield(players)
                }
            let listener = Listener(registration)
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    func start(_ challenge: Challenge, readyPlayerIDs: [String]) async throws -> Challenge {
        guard challenge.status == .waiting, Set(readyPlayerIDs).count >= Challenge.minimumReadyPlayersToStart else {
            throw ServiceError.permissionDenied
        }
        try await ServiceError.wrap {
            try await challenges.document(challenge.id).updateData([
                "status": Challenge.Status.live.rawValue,
                "startedAt": FieldValue.serverTimestamp(),
                // The rules check that the first two are joined and ready.
                "readyAtStart": readyPlayerIDs
            ])
        }
        var started = challenge
        started.status = .live
        started.startedAt = .now
        return started
    }

    // MARK: Live game (Feature 4)

    func openQuestion(_ index: Int, _ question: LiveQuestion, questionCount: Int,
                      in challengeId: String) async throws -> Challenge {
        let fields: [String: Any] = [
            "currentQuestionIndex": index,
            "currentQuestion": ["text": question.text, "options": question.options, "type": question.type.rawValue],
            "questionStartedAt": FieldValue.serverTimestamp(),
            "answersOpen": true,
            "revealedAnswerIndex": NSNull(),
            "questionCount": questionCount
        ]
        return try await runLiveStep(in: challengeId) { state in
            // Already opened (a retry or another device): nothing to do.
            if state.currentQuestionIndex >= index { return nil }
            let previousScored = index == 0 || state.lastScoredQuestionIndex == index - 1
            guard state.currentQuestionIndex == index - 1, !state.answersOpen, previousScored else {
                throw ServiceError.outOfDate
            }
            return fields
        }
    }

    func closeQuestion(_ index: Int, in challengeId: String) async throws -> Challenge {
        try await runLiveStep(in: challengeId) { state in
            guard state.currentQuestionIndex == index, state.answersOpen else { return nil }
            return ["answersOpen": false]
        }
    }

    func answers(in challengeId: String, questionIndex: Int) -> AsyncThrowingStream<[ChallengeAnswer], Error> {
        AsyncThrowingStream { continuation in
            let registration = answersQuery(challengeId, questionIndex)
                .addSnapshotListener { snapshot, error in
                    if let error { return continuation.finish(throwing: ServiceError(error)) }
                    guard let snapshot else { return }
                    continuation.yield(FirestoreCoding.decodeAll(ChallengeAnswer.self, from: snapshot))
                }
            let listener = Listener(registration)
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    func finalAnswers(in challengeId: String, questionIndex: Int) async throws -> [ChallengeAnswer] {
        try await ServiceError.wrap {
            // From the server, not the cache, so no answer accepted before closing is missed.
            let snapshot = try await answersQuery(challengeId, questionIndex).getDocuments(source: .server)
            return FirestoreCoding.decodeAll(ChallengeAnswer.self, from: snapshot)
        }
    }

    func reveal(_ index: Int, correctIndex: Int, standings: [String: PlayerStanding],
                in challengeId: String) async throws -> Challenge {
        let fields: [String: Any] = try ServiceError.wrapSync {
            [
                "revealedAnswerIndex": correctIndex,
                "standings": try Firestore.Encoder().encode(standings),
                "lastScoredQuestionIndex": index
            ]
        }
        return try await runLiveStep(in: challengeId) { state in
            // Already scored: the stored standings already include this question.
            if state.lastScoredQuestionIndex >= index { return nil }
            guard state.currentQuestionIndex == index, !state.answersOpen,
                  state.lastScoredQuestionIndex == index - 1 else {
                throw ServiceError.outOfDate
            }
            return fields
        }
    }

    func complete(_ challengeId: String, results: [String: PlayerResult]) async throws -> Challenge {
        let fields: [String: Any] = try ServiceError.wrapSync {
            [
                "status": Challenge.Status.completed.rawValue,
                "answersOpen": false,
                "results": try Firestore.Encoder().encode(results),
                // Lets each player find this challenge and add their XP (ProgressService).
                "playerIds": Array(results.keys),
                "endedAt": FieldValue.serverTimestamp()
            ]
        }
        let (completed, didComplete) = try await runLiveStepReportingWrite(in: challengeId) { state in
            guard state.status == "live" else { return nil }
            return fields
        }
        // One play for the quiz (schema: +1 when a challenge using it completes). Best effort:
        // a removed or deleted quiz mustn't stop the challenge from ending.
        if didComplete {
            try? await db.collection("quizzes").document(completed.quizId)
                .updateData(["playCount": FieldValue.increment(Int64(1))])
        }
        return completed
    }

    private func answersQuery(_ challengeId: String, _ questionIndex: Int) -> Query {
        challenges.document(challengeId).collection("answers").whereField("questionIndex", isEqualTo: questionIndex)
    }

    /// Runs one live-game step in a transaction: `update` looks at the stored state and returns the
    /// fields to write, or nil when the step was already done. Then returns the saved challenge.
    private func runLiveStep(in challengeId: String,
                             _ update: @escaping @Sendable (LiveState) throws -> [String: Any]?) async throws -> Challenge {
        try await runLiveStepReportingWrite(in: challengeId, update).challenge
    }

    /// Same, also saying whether anything was written.
    private func runLiveStepReportingWrite(in challengeId: String,
                                           _ update: @escaping @Sendable (LiveState) throws -> [String: Any]?) async throws -> (challenge: Challenge, didWrite: Bool) {
        let reference = challenges.document(challengeId)
        let didWrite = try await ServiceError.wrap {
            try await LiveTransaction.run(on: reference, in: db, update)
        }
        // Read back so the host gets server values such as questionStartedAt.
        let saved = try await ServiceError.wrap {
            guard let saved = try FirestoreCoding.decode(Challenge.self, from: try await reference.getDocument(source: .server)) else {
                throw ServiceError.notFound
            }
            return saved
        }
        return (saved, didWrite)
    }

    // MARK: Helpers

    /// One document as a stream. The listener is removed when the stream ends.
    private func listen<T>(to reference: DocumentReference,
                           _ transform: @escaping (DocumentSnapshot) throws -> T) -> AsyncThrowingStream<T, Error> {
        AsyncThrowingStream { continuation in
            let registration = reference.addSnapshotListener { snapshot, error in
                if let error { return continuation.finish(throwing: ServiceError(error)) }
                guard let snapshot else { return }
                do { continuation.yield(try transform(snapshot)) } catch { continuation.finish(throwing: error) }
            }
            let listener = Listener(registration)
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    /// Settings the host edits in Challenge Settings (Feature 2).
    private static func settings(of challenge: Challenge) -> [String: Any] {
        [
            "name": challenge.name,
            "quizId": challenge.quizId,
            "quizTitle": challenge.quizTitle,
            "categoryId": challenge.categoryId,
            "categoryName": challenge.categoryName,
            "questionCount": challenge.questionCount,
            // "No time limit" is saved as null, so it also clears an earlier limit.
            "secondsPerQuestion": challenge.secondsPerQuestion ?? NSNull(),
            "difficulty": challenge.difficulty?.rawValue ?? NSNull(),
            "visibility": challenge.visibility.rawValue,
            "maxPlayers": challenge.maxPlayers
        ]
    }

    /// A complete new document with the starting game state.
    private static func newDocument(for challenge: Challenge) throws -> [String: Any] {
        var data = try FirestoreCoding.encode(challenge)
        data.merge(settings(of: challenge)) { _, new in new }
        data["hostId"] = challenge.hostId
        data["hostName"] = challenge.hostName
        data["status"] = challenge.status.rawValue
        data["playerCount"] = 0
        data["reportCount"] = 0
        data["currentQuestionIndex"] = -1
        data["answersOpen"] = false
        data["createdAt"] = FieldValue.serverTimestamp()
        // Never set at creation.
        for key in ["currentQuestion", "questionStartedAt", "revealedAnswerIndex", "results", "startedAt", "endedAt"] {
            data.removeValue(forKey: key)
        }
        return data
    }
}

/// The stored fields a live-game step checks. Read from the raw document inside the transaction,
/// which runs off the main thread (the app's models are main-actor types).
nonisolated struct LiveState: Sendable {
    let status: String
    let currentQuestionIndex: Int
    let answersOpen: Bool
    let lastScoredQuestionIndex: Int

    init(_ snapshot: DocumentSnapshot) {
        status = snapshot.get("status") as? String ?? ""
        currentQuestionIndex = (snapshot.get("currentQuestionIndex") as? NSNumber)?.intValue ?? -1
        answersOpen = snapshot.get("answersOpen") as? Bool ?? false
        lastScoredQuestionIndex = (snapshot.get("lastScoredQuestionIndex") as? NSNumber)?.intValue ?? -1
    }
}

/// Runs a live-game step in a Firestore transaction (see FirestoreChallengeService.runLiveStep).
/// `nonisolated`: Firestore runs the transaction block on its own queue, not the main thread.
nonisolated private enum LiveTransaction {
    /// Returns true if `update` asked for a write.
    static func run(on reference: DocumentReference, in db: Firestore,
                    _ update: @escaping @Sendable (LiveState) throws -> [String: Any]?) async throws -> Bool {
        let result = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(reference)
                guard snapshot.exists else { throw ServiceError.notFound }
                let state = LiveState(snapshot)
                guard let fields = try update(state) else { return false }
                transaction.updateData(fields, forDocument: reference)
                return true
            } catch let error as ServiceError {
                errorPointer?.pointee = LiveTransaction.wrap(error)
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        return result as? Bool ?? false
    }

    /// Deletes the challenge and its `related` documents, only if nobody joined or left and the
    /// game didn't move on since they were listed. Otherwise throws `outOfDate`.
    static func delete(_ reference: DocumentReference, with related: [DocumentReference],
                       ifStatus status: String, playerCount: Int, in db: Firestore) async throws {
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(reference)
                guard snapshot.exists else { return nil }
                let state = LiveState(snapshot)
                guard state.status == status, !state.answersOpen,
                      (snapshot.get("playerCount") as? NSNumber)?.intValue == playerCount else {
                    throw ServiceError.outOfDate
                }
                related.forEach { transaction.deleteDocument($0) }
                transaction.deleteDocument(reference)
            } catch let error as ServiceError {
                errorPointer?.pointee = LiveTransaction.wrap(error)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    /// Carries a ServiceError out of the transaction (it only passes NSError).
    static let errorDomain = "Apollio.LiveTransaction"

    static func wrap(_ error: ServiceError) -> NSError {
        let code: Int = switch error {
        case .notFound: 1
        case .outOfDate: 2
        case .permissionDenied: 3
        default: 0
        }
        return NSError(domain: errorDomain, code: code)
    }
}

/// Lets a stream's termination handler (which can run on any thread) remove a Firestore listener.
nonisolated private final class Listener: @unchecked Sendable {
    private let registration: any ListenerRegistration
    init(_ registration: any ListenerRegistration) { self.registration = registration }
    func remove() { registration.remove() }
}
