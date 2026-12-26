
import Foundation

/// PlayService that reads the real quizzes published from Create Quiz (through QuizStore).
/// The multiplayer parts (other players, host start, other leaderboard rows) are still SIMULATED,
/// because that needs a backend such as Firebase.

private enum LocalError: Error {
    case quizNotFound
}

private actor LocalState {
    var meReady = false
    var lastPoints = 0
    var lastChallenge: Challenge?

    private var served: [String: QuizQuestion] = [:]

    func setReady() {
        meReady = true
    }

    func reset() {
        meReady = false
    }

    func save(points: Int) {
        lastPoints = points
    }

    func save(challenge: Challenge) {
        lastChallenge = challenge
    }

    func remember(_ questions: [QuizQuestion]) {
        served = Dictionary(
            questions.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    func question(id: String) -> QuizQuestion? {
        served[id]
    }
}

struct LocalPlayService: PlayService {
    private let state = LocalState()

    @MainActor
    private func allQuizzes() async -> [PublishedQuiz] {
        PublishedQuiz.QuizStore.shared.quizzes
    }

    private func normalizedCode(_ value: String) -> String {
        String(
            value.uppercased().filter {
                $0.isASCII && ($0.isLetter || $0.isNumber)
            }
        )
    }

    private func isValidCode(_ value: String) -> Bool {
        value.count == 6 &&
        value.allSatisfy {
            $0.isASCII && ($0.isLetter || $0.isNumber)
        }
    }

    // MARK: Real data (from Create Quiz)

    func join(code: String) async throws -> Challenge {
        let cleanCode = normalizedCode(code)

        guard isValidCode(cleanCode) else {
            throw JoinError.required
        }

        try? await Task.sleep(for: .milliseconds(400))

        // Demo codes to show the error states.
        // Existing numeric demo codes remain supported.
        switch cleanCode {
        case "000001":
            throw JoinError.expired
        case "000002":
            throw JoinError.full
        case "000003":
            throw JoinError.started
        default:
            break
        }

        guard let quiz = await allQuizzes().first(where: {
            normalizedCode($0.code) == cleanCode
        }) else {
            throw JoinError.notFound
        }

        return quiz.asChallenge
    }

    /// Only public quizzes are listed. Private ones can be joined with their code.
    func challenges() async throws -> [Challenge] {
        await allQuizzes()
            .filter(\.isPublic)
            .map(\.asChallenge)
    }

    func categories() async throws -> [String] {
        Array(
            Set(
                await allQuizzes()
                    .filter(\.isPublic)
                    .map(\.category)
            )
        ).sorted()
    }

    func questions(for challenge: Challenge) async throws -> [QuizQuestion] {
        guard let quiz = await allQuizzes().first(where: {
            $0.id == challenge.id
        }) else {
            throw LocalError.quizNotFound
        }

        let difficulty = Difficulty(rawValue: quiz.difficulty.lowercased()) ?? .medium

        let ordered = quiz.shuffleQuestions
            ? quiz.questions.shuffled()
            : quiz.questions

        let built = ordered.map { question -> QuizQuestion in
            let order = quiz.shuffleAnswers
                ? Array(question.options.indices).shuffled()
                : Array(question.options.indices)

            return QuizQuestion(
                id: question.id,
                topic: quiz.category.uppercased(),
                text: question.text,
                options: order.map { question.options[$0] },
                correctIndex: order.firstIndex(of: question.correctIndex) ?? 0,
                difficulty: difficulty
            )
        }

        await state.remember(built)
        return built
    }

    func submit(
        answers: [SubmittedAnswer],
        for challenge: Challenge
    ) async throws -> ChallengeResult {

        var correct = 0
        var points = 0
        var xp = 0

        for answer in answers {
            guard let picked = answer.selectedIndex,
                  let question = await state.question(id: answer.questionID),
                  picked == question.correctIndex else {
                continue
            }

            let reward = Scoring.reward(
                secondsTaken: answer.secondsTaken,
                limit: challenge.secondsPerQuestion,
                difficulty: question.difficulty
            )

            correct += 1
            points += reward.points
            xp += reward.xp
        }

        await state.save(points: points)
        await state.save(
            challenge: try await self.challenge(
                challenge,
                afterAnswers: answers
            )
        )

        return ChallengeResult(
            correct: correct,
            total: answers.count,
            seconds: answers.reduce(0) { $0 + $1.secondsTaken },
            points: points,
            xp: xp
        )
    }

    // MARK: Simulated multiplayer (needs a backend)

    func participants(for challenge: Challenge) -> AsyncStream<[Participant]> {
        let state = state

        return AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    let ready = await state.meReady

                    continuation.yield([
                        Participant(id: "p1", name: "Alex K.", isReady: true, isMe: false),
                        Participant(id: "p2", name: "Lina M.", isReady: true, isMe: false),
                        Participant(id: "p3", name: "Sami A.", isReady: true, isMe: false),
                        Participant(id: "p4", name: "You", isReady: ready, isMe: true)
                    ])

                    try? await Task.sleep(for: .milliseconds(500))
                }

                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
                Task {
                    await state.reset()
                }
            }
        }
    }

    func setReady(in challenge: Challenge) async throws {
        await state.setReady()
    }

    func challengeStarted(_ challenge: Challenge) async {
        while !(await state.meReady) {
            if Task.isCancelled {
                return
            }

            try? await Task.sleep(for: .milliseconds(300))
        }

        try? await Task.sleep(for: .seconds(2))
    }

    // MARK: Standings (sample data in the shared Challenge fields)

    var playerID: String {
        SampleStandings.myID
    }

    func challenge(
        _ challenge: Challenge,
        afterAnswers answers: [SubmittedAnswer]
    ) async throws -> Challenge {

        var questions: [QuizQuestion] = []

        for answer in answers {
            if let question = await state.question(id: answer.questionID) {
                questions.append(question)
            }
        }

        return SampleStandings.challenge(
            challenge,
            after: answers,
            questions: questions
        )
    }

    func completedChallenge(_ challenge: Challenge) async throws -> Challenge {
        SampleStandings.completed(
            await state.lastChallenge ?? challenge
        )
    }

    func leaderboard(for challenge: Challenge) async throws -> [LeaderboardEntry] {
        let myPoints = await state.lastPoints

        let entries = [
            LeaderboardEntry(id: "l1", name: "Lina M.", points: 2000, isMe: false),
            LeaderboardEntry(id: "l2", name: "Sami A.", points: 1000, isMe: false),
            LeaderboardEntry(id: "me", name: "You", points: myPoints, isMe: true)
        ]

        return entries.sorted {
            $0.points > $1.points
        }
    }
}
