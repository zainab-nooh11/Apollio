import Foundation

// TEMPORARY: sample data so the screens can run before the backend / Create Quiz is connected.
// Delete this file when the real service is ready and change PlayDependencies.service.

/// Small amount of state the fake service needs (is the current user ready, last score).
private actor PreviewState {
    var meReady = false
    var lastPoints = 0
    /// The challenge after the last submit, for the final leaderboard.
    var lastChallenge: Challenge?

    func setReady() { meReady = true }
    func reset() { meReady = false }
    func save(points: Int) { lastPoints = points }
    func save(challenge: Challenge) { lastChallenge = challenge }
}

struct PreviewPlayService: PlayService {
    private let state = PreviewState()

    // MARK: Sample data

    /// Public challenges (shown in Discover). Different time limits to test the timer:
    /// 20s, 10s, 30s and nil (no time limit).
    private static let challenges: [Challenge] = [
        Challenge(id: "c1", title: "Bahrain Heritage", code: "274819", category: "Bahrain",
                  questionCount: 3, players: 18, maxPlayers: 30, secondsPerQuestion: 20,
                  isPublic: true),
        Challenge(id: "c2", title: "Science Sprint", code: "310452", category: "Science",
                  questionCount: 3, players: 9, maxPlayers: 20, secondsPerQuestion: 10,
                  isPublic: true),
        Challenge(id: "c3", title: "Rooted in Nature", code: "558201", category: "Nature",
                  questionCount: 3, players: 3, maxPlayers: 20, secondsPerQuestion: 30,
                  isPublic: true),
        Challenge(id: "c4", title: "Bahrain Through Time", code: "902337", category: "History",
                  questionCount: 3, players: 24, maxPlayers: 30, secondsPerQuestion: nil,
                  isPublic: true)
    ]

    /// Private challenge: not listed in Discover, join it with the code 274823.
    private static let privateChallenge = Challenge(
        id: "c5", title: "Friends Quiz Night", code: "274823", category: "General",
        questionCount: 3, players: 4, maxPlayers: 10, secondsPerQuestion: nil, isPublic: false)

    private static let questions: [QuizQuestion] = [
        QuizQuestion(id: "q1", topic: "THE SOLAR SYSTEM", text: "Which planet has the longest day?",
                     options: ["Mercury", "Venus", "Mars", "Jupiter"], correctIndex: 1, difficulty: .hard),
        QuizQuestion(id: "q2", topic: "THE SOLAR SYSTEM", text: "Which planet is known as the Red Planet?",
                     options: ["Venus", "Mars", "Saturn", "Neptune"], correctIndex: 1, difficulty: .easy),
        QuizQuestion(id: "q3", topic: "THE SOLAR SYSTEM", text: "Which planet has the most moons?",
                     options: ["Saturn", "Earth", "Mercury", "Mars"], correctIndex: 0, difficulty: .medium)
    ]

    private static func roster(meReady: Bool) -> [Participant] {
        [
            Participant(id: "p1", name: "Alex K.", isReady: true, isMe: false),
            Participant(id: "p2", name: "Lina M.", isReady: true, isMe: false),
            Participant(id: "p3", name: "Sami A.", isReady: true, isMe: false),
            Participant(id: "p4", name: "Noor H.", isReady: meReady, isMe: true)
        ]
    }

    // MARK: Sprint 1

    /// Test codes: 274819 works (public), 274823 works (private), 274820 expired,
    /// 274821 full, 274822 started, empty = required.
    func join(code: String) async throws -> Challenge {
        let digits = code.filter(\.isNumber)
        guard !digits.isEmpty else { throw JoinError.required }
        try? await Task.sleep(for: .milliseconds(600))
        switch digits {
        case "274820": throw JoinError.expired
        case "274821": throw JoinError.full
        case "274822": throw JoinError.started
        case "274823": return Self.privateChallenge
        default:       return Self.challenges[0]
        }
    }

    func challenges() async throws -> [Challenge] { Self.challenges }

    func categories() async throws -> [String] { ["Bahrain", "Science", "History", "Nature"] }

    // MARK: Sprint 2

    func questions(for challenge: Challenge) async throws -> [QuizQuestion] {
        try? await Task.sleep(for: .milliseconds(400))
        // A new order every play, like the creator's "Shuffle questions" setting.
        return Self.questions.shuffled()
    }

    func participants(for challenge: Challenge) -> AsyncStream<[Participant]> {
        let state = state
        return AsyncStream { continuation in
            // Re-emit the roster twice a second so the UI sees the "ready" changes.
            let task = Task {
                while !Task.isCancelled {
                    let ready = await state.meReady
                    continuation.yield(Self.roster(meReady: ready))
                    try? await Task.sleep(for: .milliseconds(500))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
                // The player left the waiting room: reset the fake "ready" state.
                Task { await state.reset() }
            }
        }
    }

    func setReady(in challenge: Challenge) async throws {
        await state.setReady()
    }

    func challengeStarted(_ challenge: Challenge) async {
        // Pretend the host starts 2 seconds after the current user is ready.
        while !(await state.meReady) {
            if Task.isCancelled { return }
            try? await Task.sleep(for: .milliseconds(300))
        }
        try? await Task.sleep(for: .seconds(2))
    }

    func submit(answers: [SubmittedAnswer], for challenge: Challenge) async throws -> ChallengeResult {
        // Stand-in for the server-side scoring (the real server does this, not the app).
        // Faster answers and harder questions earn more points and XP.
        var correct = 0
        var points = 0
        var xp = 0

        for answer in answers {
            guard let picked = answer.selectedIndex,
                  let question = Self.questions.first(where: { $0.id == answer.questionID }),
                  picked == question.correctIndex else { continue }

            let reward = Scoring.reward(secondsTaken: answer.secondsTaken,
                                        limit: challenge.secondsPerQuestion,
                                        difficulty: question.difficulty)
            correct += 1
            points += reward.points
            xp += reward.xp
        }

        await state.save(points: points)
        await state.save(challenge: try await self.challenge(challenge, afterAnswers: answers))
        return ChallengeResult(correct: correct,
                               total: answers.count,
                               seconds: answers.reduce(0) { $0 + $1.secondsTaken },
                               points: points,
                               xp: xp)
    }

    // MARK: Standings (sample data in the shared Challenge fields)

    var playerID: String { SampleStandings.myID }

    func challenge(_ challenge: Challenge, afterAnswers answers: [SubmittedAnswer]) async throws -> Challenge {
        SampleStandings.challenge(challenge, after: answers, questions: Self.questions)
    }

    func completedChallenge(_ challenge: Challenge) async throws -> Challenge {
        SampleStandings.completed(await state.lastChallenge ?? challenge)
    }

    func leaderboard(for challenge: Challenge) async throws -> [LeaderboardEntry] {
        let myPoints = await state.lastPoints
        let entries = [
            LeaderboardEntry(id: "l1", name: "Lina M.", points: 2000, isMe: false),
            LeaderboardEntry(id: "l2", name: "Sami A.", points: 1000, isMe: false),
            LeaderboardEntry(id: "me", name: "You", points: myPoints, isMe: true)
        ]
        return entries.sorted { $0.points > $1.points }
    }
}
