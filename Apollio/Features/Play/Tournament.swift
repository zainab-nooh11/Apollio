import Foundation

/// A tournament: 2 or 3 challenges played one after another.
/// Every player's scores from all the challenges are added together to give an overall
/// leaderboard and a winner.
///
/// The overall scores are NOT stored anywhere. They are worked out here from each challenge's
/// `results`, which the host already saves, so no new score fields are needed.
struct Tournament: Identifiable, Hashable, Sendable {
    /// A tournament has 2 or 3 challenges.
    static let challengeLimits = 2...3

    let id: String
    var name: String
    var hostName: String
    var categoryName: String
    /// In play order (round 1 first).
    var challenges: [Challenge]
    /// The host's UID. Set by the host side (Core/Services/TournamentHostService.swift).
    var hostId = ""
    /// Public (listed in Discover) or private, shown to the host as Hidden.
    var visibility: ContentVisibility = .public

    // MARK: Progress

    /// Challenges removed by an administrator are skipped.
    private var activeChallenges: [Challenge] {
        challenges.filter { $0.status != .removed }
    }

    var challengeCount: Int { activeChallenges.count }

    var completedCount: Int {
        activeChallenges.filter { $0.status == .completed }.count
    }

    var questionCount: Int {
        activeChallenges.reduce(0) { $0 + $1.questionCount }
    }

    /// Fewer than 2 challenges are left (an administrator removed the others). It isn't listed in
    /// Discover and has no next challenge or winner. The challenges left are played as normal ones.
    var isUnavailable: Bool {
        challengeCount < Self.challengeLimits.lowerBound
    }

    /// All challenges are finished, so the winner is known.
    var isComplete: Bool {
        !isUnavailable && completedCount == challengeCount
    }

    /// The first challenge that is not finished yet.
    var nextChallenge: Challenge? {
        isUnavailable ? nil : activeChallenges.first { $0.status != .completed }
    }

    /// 1-based position of `nextChallenge` ("Challenge 2 of 3").
    var nextChallengeNumber: Int? {
        guard let next = nextChallenge,
              let index = activeChallenges.firstIndex(where: { $0.id == next.id }) else { return nil }
        return index + 1
    }

    /// Challenges in play order, without the removed ones.
    var playableChallenges: [Challenge] { activeChallenges }

    // MARK: Scores

    /// Overall leaderboard: each player's points, correct answers and time added up over all
    /// the challenges. Best first. Players with the same score, correct answers and time
    /// share a rank (1, 2, 2, 4), the same rule the host uses inside a challenge.
    var standings: [PlayerResult] {
        var totals: [String: PlayerResult] = [:]

        for challenge in activeChallenges {
            for result in challenge.leaderboard {
                var total = totals[result.playerId] ?? PlayerResult(
                    name: result.name, score: 0, correctCount: 0,
                    totalSeconds: 0, rank: 0, xpEarned: 0, playerId: result.playerId)
                total.name = result.name
                total.score += result.score
                total.correctCount += result.correctCount
                total.totalSeconds += result.totalSeconds
                total.xpEarned += result.xpEarned
                totals[result.playerId] = total
            }
        }

        let sorted = totals.values.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.correctCount != b.correctCount { return a.correctCount > b.correctCount }
            if a.totalSeconds != b.totalSeconds { return a.totalSeconds < b.totalSeconds }
            return a.name < b.name
        }

        var ranked: [PlayerResult] = []
        for (index, var row) in sorted.enumerated() {
            if let previous = ranked.last, Self.isTied(previous, row) {
                row.rank = previous.rank
            } else {
                row.rank = index + 1
            }
            ranked.append(row)
        }
        return ranked
    }

    /// The winner (or winners, when tied). Empty until every challenge is completed.
    var winners: [PlayerResult] {
        guard isComplete else { return [] }
        return standings.filter { $0.rank == 1 && $0.score > 0 }
    }

    /// A player's points in one challenge, or nil when they have no result there.
    func score(of playerID: String, in challenge: Challenge) -> Int? {
        challenge.results?[playerID]?.score
    }

    private static func isTied(_ a: PlayerResult, _ b: PlayerResult) -> Bool {
        a.score == b.score && a.correctCount == b.correctCount && a.totalSeconds == b.totalSeconds
    }
}
