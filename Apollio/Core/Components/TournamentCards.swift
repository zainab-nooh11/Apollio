//
//  TournamentCards.swift
//  Apollio
//
//  Created by Zainab Nooh on 30/12/2026.
//

import SwiftUI

/// "1 of 3 challenges completed" with its bar. Used by the host's and the players' tournament screens.
struct TournamentProgressCard: View {
    let tournament: Tournament

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                Text(tournament.progressText)
                    .font(.appSubheadline.weight(.semibold))
                    .foregroundStyle(Color.appTextPrimary)
                ProgressView(value: Double(tournament.completedCount), total: Double(max(tournament.challengeCount, 1)))
                    .tint(Color.appPrimaryButton)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The overall leaderboard before any challenge has ended.
struct TournamentNoResultsCard: View {
    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("No results yet"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L("Players appear here after the first challenge ends."))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension Tournament {
    /// "1 of 3 challenges completed"
    var progressText: String {
        challengeCount == 1
            ? L("\(completedCount) of 1 challenge completed")
            : String(format: L("%1$d of %2$d challenges completed"), completedCount, challengeCount)
    }

    /// "After challenge 1", for a waiting challenge that isn't the next one. Shown instead of the
    /// Waiting badge, so only the challenge to play now looks open.
    func orderText(for challenge: Challenge, current: Challenge?) -> String? {
        guard !isUnavailable, challenge.status == .waiting, challenge.id != current?.id,
              let index = playableChallenges.firstIndex(where: { $0.id == challenge.id }), index > 0 else { return nil }
        return String(format: L("After challenge %d"), index)
    }

    func includes(challengeId: String) -> Bool {
        challenges.contains { $0.id == challengeId }
    }

    /// Numbers of the challenges to finish before this one, e.g. [1, 2] for the third. Empty when
    /// it's this one's turn, it isn't in the tournament, or the tournament is unavailable.
    func unfinishedNumbers(before challengeId: String) -> [Int] {
        guard !isUnavailable, let position = playableChallenges.firstIndex(where: { $0.id == challengeId }) else { return [] }
        return playableChallenges[..<position].indices.filter { playableChallenges[$0].status != .completed }.map { $0 + 1 }
    }

    /// "Tournament winner · 2,400 points in total"
    func winnerText(points: Int) -> String {
        "\(L(winners.count > 1 ? "Tournament winners" : "Tournament winner")) · \(points.formatted()) \(L("points in total"))"
    }

    /// Not started, In progress or Finished, for Discover.
    var progressStyle: StatusBadge.Style {
        if isComplete { return .finished }
        let hasStarted = playableChallenges.contains { $0.status == .live || $0.status == .completed }
        return hasStarted ? .inProgress : .notStarted
    }
}
