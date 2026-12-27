import Foundation

// TEMPORARY: sample standings for PreviewPlayService and LocalPlayService, stored in the shared
// `Challenge` exactly where the host saves the real ones (`standings`, then `results`).
// Delete this file when the Firestore PlayService is ready.

enum SampleStandings {
    static let myID = "me"

    /// The challenge after the player's `answers` so far, with two sample players.
    /// Points use the same `Scoring` as the sample `submit`, so every screen shows the same total.
    static func challenge(_ challenge: Challenge, after answers: [SubmittedAnswer],
                          questions: [QuizQuestion]) -> Challenge {
        let mine = answers.map { answer -> (PlayerStanding.Outcome, Int, Double) in
            let seconds = Double(answer.secondsTaken)
            guard let picked = answer.selectedIndex else { return (.noAnswer, 0, seconds) }
            guard let question = questions.first(where: { $0.id == answer.questionID }),
                  picked == question.correctIndex else { return (.wrong, 0, seconds) }
            let reward = Scoring.reward(secondsTaken: answer.secondsTaken, limit: challenge.secondsPerQuestion,
                                        difficulty: question.difficulty)
            return (.correct, reward.points, seconds)
        }
        // Lina gets the first two right and Sami only the second: 2,000 and 1,000 points at the end.
        let lina = answers.indices.map { $0 < 2 ? (PlayerStanding.Outcome.correct, 1_000, 5.0) : (.wrong, 0, 5.0) }
        let sami = answers.indices.map { $0 == 1 ? (PlayerStanding.Outcome.correct, 1_000, 8.0) : (.noAnswer, 0, 8.0) }

        var updated = challenge
        updated.currentQuestionIndex = answers.count - 1
        updated.lastScoredQuestionIndex = answers.count - 1
        updated.standings = ScoreCalculator.ranked([
            "l1": standing("Lina M.", lina),
            "l2": standing("Sami A.", sami),
            myID: standing("Noor H.", mine)
        ])
        return updated
    }

    /// The finished challenge, with the final leaderboard in `results`.
    static func completed(_ challenge: Challenge) -> Challenge {
        var completed = challenge
        completed.status = .completed
        completed.results = ScoreCalculator.results(from: challenge.standings ?? [:])
        return completed
    }

    private static func standing(_ name: String, _ rounds: [(PlayerStanding.Outcome, Int, Double)]) -> PlayerStanding {
        var standing = PlayerStanding.starting(name: name)
        for (outcome, points, seconds) in rounds {
            standing.score += points
            standing.correctCount += outcome == .correct ? 1 : 0
            standing.answeredCount += outcome == .noAnswer ? 0 : 1
            standing.totalSeconds += seconds
            standing.lastPoints = points
            standing.lastOutcome = outcome
        }
        return standing
    }
}
