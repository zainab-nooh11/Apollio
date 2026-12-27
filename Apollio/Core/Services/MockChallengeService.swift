//
//  MockChallengeService.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation

/// In-memory ChallengeService for previews, and for running without GoogleService-Info.plist.
/// Changes last until the app is closed.
final class MockChallengeService: ChallengeService {
    private var stored: [String: Challenge]

    init(challenges: [Challenge] = Challenge.samples) {
        stored = Dictionary(uniqueKeysWithValues: challenges.map { ($0.id, $0) })
    }

    func newChallengeID() -> String { UUID().uuidString }

    func challenge(id: String) async throws -> Challenge? { stored[id] }

    func challenges(hostedBy hostId: String) async throws -> [Challenge] {
        try await Task.sleep(for: .milliseconds(300))
        return stored.values.filter { $0.hostId == hostId }
            .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
    }

    func challengeCount(hostedBy hostId: String) async throws -> Int {
        stored.values.count { $0.hostId == hostId }
    }

    func updateHostName(_ name: String, hostedBy hostId: String) async throws {
        for (id, challenge) in stored where challenge.hostId == hostId { stored[id]?.hostName = name }
    }

    func saveDraft(_ challenge: Challenge) async throws -> Challenge {
        guard challenge.isNew || stored[challenge.id]?.status == .draft else { throw ServiceError.permissionDenied }
        var saved = challenge
        saved.status = .draft
        saved.createdAt = saved.createdAt ?? .now
        stored[saved.id] = saved
        return saved
    }

    func openLobby(_ challenge: Challenge) async throws -> Challenge {
        try await Task.sleep(for: .milliseconds(400))
        var opened = challenge
        opened.status = .waiting
        opened.createdAt = opened.createdAt ?? .now
        if opened.joinCode == nil {
            let used = Set(stored.values.compactMap(\.joinCode))
            var code = CodeGenerator.joinCode()
            while used.contains(code) { code = CodeGenerator.joinCode() }
            opened.joinCode = code
        }
        stored[opened.id] = opened
        return opened
    }

    func delete(_ challenge: Challenge) async throws {
        guard let current = stored[challenge.id] else { return }
        guard Challenge.deletableStatuses.contains(current.status) else { throw ServiceError.outOfDate }
        stored[challenge.id] = nil
    }

    // MARK: Lobby

    /// Sends the stored challenge once (the mock has no other devices changing it).
    func updates(of challengeId: String) -> AsyncThrowingStream<Challenge, Error> {
        AsyncThrowingStream { continuation in
            if let challenge = stored[challengeId] {
                continuation.yield(challenge)
            } else {
                continuation.finish(throwing: ServiceError.notFound)
            }
        }
    }

    /// Sample players for previews; one more becomes ready after a moment, to show live updates.
    func players(in challengeId: String) -> AsyncThrowingStream<[ChallengePlayer], Error> {
        let count = stored[challengeId]?.playerCount ?? 0
        var players = Array(ChallengePlayer.samples.prefix(count))
        return AsyncThrowingStream { continuation in
            continuation.yield(players)
            guard let index = players.firstIndex(where: { !$0.isReady }) else { return }
            let task = Task {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                players[index].isReady = true
                continuation.yield(players)
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func start(_ challenge: Challenge, readyPlayerIDs: [String]) async throws -> Challenge {
        try await Task.sleep(for: .milliseconds(400))
        guard challenge.status == .waiting, Set(readyPlayerIDs).count >= Challenge.minimumReadyPlayersToStart else {
            throw ServiceError.permissionDenied
        }
        var started = challenge
        started.status = .live
        started.startedAt = .now
        stored[started.id] = started
        return started
    }

    // MARK: Live game
    // The sample players answer by themselves, so the host screen can be tried without Firebase.

    private var simulatedAnswers: [String: [ChallengeAnswer]] = [:]

    private func live(_ challengeId: String) throws -> Challenge {
        guard let challenge = stored[challengeId] else { throw ServiceError.notFound }
        return challenge
    }

    func openQuestion(_ index: Int, _ question: LiveQuestion, questionCount: Int,
                      in challengeId: String) async throws -> Challenge {
        var challenge = try live(challengeId)
        if challenge.currentQuestionIndex >= index { return challenge }
        guard challenge.status == .live, challenge.currentQuestionIndex == index - 1, !challenge.answersOpen else {
            throw ServiceError.outOfDate
        }
        challenge.currentQuestionIndex = index
        challenge.currentQuestion = question
        challenge.questionStartedAt = .now
        challenge.answersOpen = true
        challenge.revealedAnswerIndex = nil
        challenge.questionCount = questionCount
        stored[challengeId] = challenge

        // Each sample player answers once, at a random moment before the time limit.
        let limit = Double(challenge.secondsPerQuestion ?? 8)
        let players = ChallengePlayer.samples.prefix(challenge.playerCount)
        simulatedAnswers["\(challengeId)#\(index)"] = players.map { player in
            ChallengeAnswer(id: ChallengeAnswer.documentID(questionIndex: index, playerId: player.id),
                            playerId: player.id, questionIndex: index,
                            selectedIndex: Int.random(in: 0..<question.options.count),
                            answeredAt: .now.addingTimeInterval(Double.random(in: 1...(max(limit - 1, 2)))))
        }
        return challenge
    }

    func closeQuestion(_ index: Int, in challengeId: String) async throws -> Challenge {
        var challenge = try live(challengeId)
        guard challenge.currentQuestionIndex == index, challenge.answersOpen else { return challenge }
        challenge.answersOpen = false
        stored[challengeId] = challenge
        return challenge
    }

    /// Answers whose time has come, checked twice a second.
    func answers(in challengeId: String, questionIndex: Int) -> AsyncThrowingStream<[ChallengeAnswer], Error> {
        let all = simulatedAnswers["\(challengeId)#\(questionIndex)"] ?? []
        return AsyncThrowingStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    continuation.yield(all.filter { ($0.answeredAt ?? .distantFuture) <= .now })
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func finalAnswers(in challengeId: String, questionIndex: Int) async throws -> [ChallengeAnswer] {
        try await Task.sleep(for: .milliseconds(300))
        return (simulatedAnswers["\(challengeId)#\(questionIndex)"] ?? []).filter { ($0.answeredAt ?? .distantFuture) <= .now }
    }

    func reveal(_ index: Int, correctIndex: Int, standings: [String: PlayerStanding],
                in challengeId: String) async throws -> Challenge {
        var challenge = try live(challengeId)
        if challenge.lastScoredQuestionIndex >= index { return challenge }
        guard challenge.currentQuestionIndex == index, !challenge.answersOpen else { throw ServiceError.outOfDate }
        challenge.revealedAnswerIndex = correctIndex
        challenge.standings = standings
        challenge.lastScoredQuestionIndex = index
        stored[challengeId] = challenge
        return challenge
    }

    func complete(_ challengeId: String, results: [String: PlayerResult]) async throws -> Challenge {
        try await Task.sleep(for: .milliseconds(300))
        var challenge = try live(challengeId)
        guard challenge.status == .live else { return challenge }
        challenge.status = .completed
        challenge.answersOpen = false
        challenge.results = results
        challenge.endedAt = .now
        stored[challengeId] = challenge
        return challenge
    }
}

extension ChallengePlayer {
    /// Sample players for previews and the mock service.
    static let samples: [ChallengePlayer] = [
        ChallengePlayer(id: "u1", name: "Lina M.", isReady: true, joinedAt: .now.addingTimeInterval(-300)),
        ChallengePlayer(id: "u2", name: "Omar H.", isReady: true, joinedAt: .now.addingTimeInterval(-240)),
        ChallengePlayer(id: "u3", name: "Sami A.", isReady: false, joinedAt: .now.addingTimeInterval(-120)),
        ChallengePlayer(id: "u4", name: "Noor K.", isReady: false, joinedAt: .now.addingTimeInterval(-60))
    ]
}

extension Challenge {
    /// Sample data for previews and the mock service. Host "player-001" is the mock player.
    static let samples: [Challenge] = {
        let day: TimeInterval = 86_400
        func sample(_ id: String, _ name: String, quiz: String, questions: Int, _ visibility: ContentVisibility,
                    _ status: Status, players: Int = 0, daysAgo: Double, code: String? = nil) -> Challenge {
            Challenge(id: id, name: name, hostId: "player-001", hostName: "Alex Kareem",
                      quizId: quiz, quizTitle: quiz == "quiz-bahrain" ? "Discover Bahrain" : "Space Basics",
                      categoryId: "bahrain-history", categoryName: "Bahrain History",
                      questionCount: questions, secondsPerQuestion: 20,
                      difficulty: quiz == "quiz-bahrain" ? .easy : .medium, visibility: visibility,
                      maxPlayers: 20, playerCount: players, status: status, joinCode: code,
                      createdAt: .now.addingTimeInterval(-daysAgo * day))
        }
        var completed = sample("ch-done", "Bahrain Heritage Night", quiz: "quiz-bahrain", questions: 2,
                               .public, .completed, players: 4, daysAgo: 6, code: "274819")
        completed.endedAt = .now.addingTimeInterval(-6 * day + 900)
        completed.results = [
            "u1": PlayerResult(name: "Lina M.", score: 1_960, correctCount: 2, totalSeconds: 14, rank: 1, xpEarned: 40),
            "u2": PlayerResult(name: "Omar H.", score: 1_720, correctCount: 2, totalSeconds: 21, rank: 2, xpEarned: 30),
            "u3": PlayerResult(name: "Sami A.", score: 880, correctCount: 1, totalSeconds: 25, rank: 3, xpEarned: 20),
            "u4": PlayerResult(name: "Noor K.", score: 0, correctCount: 0, totalSeconds: 40, rank: 4, xpEarned: 10)
        ]
        return [
            sample("ch-live", "Pearl Divers Quiz", quiz: "quiz-bahrain", questions: 2, .public, .live, players: 6, daysAgo: 0.1, code: "558201"),
            sample("ch-wait", "Tech Titans", quiz: "quiz-science", questions: 1, .private, .waiting, players: 3, daysAgo: 1, code: "310452"),
            sample("ch-draft", "Weekend Trivia Night", quiz: "quiz-bahrain", questions: 2, .private, .draft, daysAgo: 2),
            completed,
            // Public and waiting, so they can be added to a tournament.
            sample("ch-wait-2", "Forts of Bahrain", quiz: "quiz-bahrain", questions: 2, .public, .waiting, players: 2, daysAgo: 3, code: "640118"),
            sample("ch-wait-3", "Space Sprint", quiz: "quiz-science", questions: 1, .public, .waiting, daysAgo: 4, code: "905327"),
            // Same quiz as "Forts of Bahrain", so they can't be in one tournament.
            sample("ch-wait-4", "Pearls and Souqs", quiz: "quiz-bahrain", questions: 2, .public, .waiting, daysAgo: 5, code: "417736")
        ]
    }()
}
