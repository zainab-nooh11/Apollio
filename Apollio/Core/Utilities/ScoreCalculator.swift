//
//  ScoreCalculator.swift
//  Apollio
//
//  Created by Zainab Nooh on 14/12/2026.
//

import Foundation

/// The one place live challenges are scored and ranked (decision 3: the host's device scores).
/// Pure functions with no Firebase, so the host, previews and future features
/// (progress, rankings, tournaments) all use the same rules.
enum ScoreCalculator {
    /// A correct answer earns 1,000 points when answered at once, falling evenly to 500 at the
    /// time limit. Without a time limit every correct answer earns 1,000. Wrong or missing: 0.
    static let maximumPoints = 1_000
    static let minimumCorrectPoints = 500

    static func points(isCorrect: Bool, secondsTaken: Double, secondsPerQuestion: Int?) -> Int {
        guard isCorrect else { return 0 }
        guard let limit = secondsPerQuestion, limit > 0 else { return maximumPoints }
        let fraction = min(max(secondsTaken / Double(limit), 0), 1)
        let range = Double(maximumPoints - minimumCorrectPoints)
        return Int((Double(maximumPoints) - range * fraction).rounded())
    }

    /// Seconds from the question opening to the answer, both server times, kept within the limit.
    static func secondsTaken(answeredAt: Date?, questionStartedAt: Date?, secondsPerQuestion: Int?) -> Double {
        guard let answeredAt, let questionStartedAt else { return Double(secondsPerQuestion ?? 0) }
        let seconds = max(answeredAt.timeIntervalSince(questionStartedAt), 0)
        guard let limit = secondsPerQuestion else { return seconds }
        return min(seconds, Double(limit))
    }

    /// The standings after scoring one question.
    /// - previous: the standings before this question (`Challenge.standings`).
    /// - players: everyone who joined. A player without an answer scores 0 for the question.
    /// - answers: answers to this question; other questions' answers and unknown players are ignored,
    ///   and only one answer per player counts.
    static func standings(afterQuestion questionIndex: Int,
                          correctIndex: Int,
                          answers: [ChallengeAnswer],
                          players: [ChallengePlayer],
                          previous: [String: PlayerStanding],
                          questionStartedAt: Date?,
                          secondsPerQuestion: Int?) -> [String: PlayerStanding] {
        var answerByPlayer: [String: ChallengeAnswer] = [:]
        for answer in answers where answer.questionIndex == questionIndex && answerByPlayer[answer.playerId] == nil {
            answerByPlayer[answer.playerId] = answer
        }

        var updated = previous
        for player in players where updated[player.id] == nil {
            updated[player.id] = .starting(name: player.name, hasLeft: player.hasLeft)
        }

        let leftIDs = Set(players.filter(\.hasLeft).map(\.id))
        for (uid, standing) in updated {
            var standing = standing
            standing.hasLeft = standing.hasLeft || leftIDs.contains(uid)
            if let answer = answerByPlayer[uid], let selected = answer.selectedIndex {
                let isCorrect = selected == correctIndex
                let seconds = secondsTaken(answeredAt: answer.answeredAt, questionStartedAt: questionStartedAt,
                                           secondsPerQuestion: secondsPerQuestion)
                standing.lastPoints = points(isCorrect: isCorrect, secondsTaken: seconds, secondsPerQuestion: secondsPerQuestion)
                standing.lastOutcome = isCorrect ? .correct : .wrong
                standing.answeredCount += 1
                standing.correctCount += isCorrect ? 1 : 0
                standing.totalSeconds += seconds
            } else {
                standing.lastPoints = 0
                standing.lastOutcome = .noAnswer
                standing.totalSeconds += Double(secondsPerQuestion ?? 0)
            }
            standing.score += standing.lastPoints
            updated[uid] = standing
        }
        return ranked(updated)
    }

    /// Ranks by score, then correct answers, then less time. Players equal on all three share a
    /// rank and the next rank is skipped (1, 2, 2, 4), so the order never depends on luck.
    static func ranked(_ standings: [String: PlayerStanding]) -> [String: PlayerStanding] {
        let order = standings.sorted { lhs, rhs in
            if !isTied(lhs.value, rhs.value) { return comesBefore(lhs.value, rhs.value) }
            return (lhs.value.name, lhs.key) < (rhs.value.name, rhs.key)
        }
        var ranked = standings
        var previous: PlayerStanding?
        var previousRank = 0
        for (position, entry) in order.enumerated() {
            let rank = previous.map { isTied($0, entry.value) } == true ? previousRank : position + 1
            ranked[entry.key]?.rank = rank
            previous = entry.value
            previousRank = rank
        }
        return ranked
    }

    private static func comesBefore(_ a: PlayerStanding, _ b: PlayerStanding) -> Bool {
        if a.score != b.score { return a.score > b.score }
        if a.correctCount != b.correctCount { return a.correctCount > b.correctCount }
        return roundedTime(a) < roundedTime(b)
    }

    private static func isTied(_ a: PlayerStanding, _ b: PlayerStanding) -> Bool {
        a.score == b.score && a.correctCount == b.correctCount && roundedTime(a) == roundedTime(b)
    }

    /// Tenths of a second, so tiny timing noise doesn't split a real tie.
    private static func roundedTime(_ standing: PlayerStanding) -> Int {
        Int((standing.totalSeconds * 10).rounded())
    }

    // MARK: Final results

    /// XP for one player (agreed 20 Dec 2026), at most 80 per challenge; 100 XP is one level:
    /// - 10 for taking part (answering at least one question), otherwise nothing
    /// - 5 per correct answer, up to 50
    /// - 20 / 10 / 5 for the top three who scored, but never for last place
    /// firestore.rules rejects more than 80, so change both together.
    /// - lastRank: the lowest place in this challenge.
    static func xp(for standing: PlayerStanding, lastRank: Int) -> Int {
        guard standing.answeredCount > 0 else { return 0 }
        var xp = 10 + min(5 * standing.correctCount, 50)
        // Everyone tied in first place isn't last.
        if standing.score > 0, standing.rank == 1 || standing.rank < lastRank {
            switch standing.rank {
            case 1: xp += 20
            case 2: xp += 10
            case 3: xp += 5
            default: break
            }
        }
        return xp
    }

    /// The final leaderboard (`Challenge.results`) from the final standings.
    static func results(from standings: [String: PlayerStanding]) -> [String: PlayerResult] {
        let standings = ranked(standings)
        let lastRank = standings.values.map(\.rank).max() ?? 1
        return standings.mapValues { standing in
            PlayerResult(name: standing.name, score: standing.score, correctCount: standing.correctCount,
                         totalSeconds: Int(standing.totalSeconds.rounded()), rank: standing.rank,
                         xpEarned: xp(for: standing, lastRank: lastRank))
        }
    }
}
