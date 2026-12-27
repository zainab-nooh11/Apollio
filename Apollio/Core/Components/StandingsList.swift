//
//  StandingsList.swift
//  Apollio
//
//  Created by Zainab Nooh on 19/12/2026.
//

import SwiftUI

/// Ranked players in a card: a challenge's standings and results (Features 4 and 12), and the
/// global Rankings (Feature 10). Display only: the order, ranks and scores are worked out before.
///
///     // After each question
///     StandingsList(standings: challenge.rankedStandings, currentPlayerID: myUid)
///     // Final results
///     StandingsList(results: challenge.leaderboard, questionCount: challenge.questionCount, currentPlayerID: myUid)
///
/// `currentPlayerID` highlights that player's row. The host doesn't play, so it leaves it out.
struct StandingsList: View {
    private let rows: [StandingRow]
    private let emptyMessage: String

    /// The standings after a question: points gained and how each player answered.
    init(standings: [PlayerStanding], currentPlayerID: String? = nil) {
        rows = standings.map { StandingRow(standing: $0, isMe: $0.id == currentPlayerID) }
        emptyMessage = "No players to rank yet."
    }

    /// The final results: how many questions each player got right.
    init(results: [PlayerResult], questionCount: Int, currentPlayerID: String? = nil) {
        rows = results.map { StandingRow(result: $0, questionCount: questionCount, isMe: $0.id == currentPlayerID) }
        emptyMessage = "No player results were recorded for this challenge."
    }

    /// The global Rankings: total XP and level.
    init(rankings: [RankedPlayer], currentPlayerID: String? = nil) {
        rows = rankings.map { StandingRow(ranking: $0, isMe: $0.id == currentPlayerID) }
        emptyMessage = "No players to rank yet."
    }

    var body: some View {
        AppCard {
            if rows.isEmpty {
                Text(emptyMessage)
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextSecondary)
                    .frame(maxWidth: .infinity)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        row
                        if row.id != rows.last?.id {
                            Divider().padding(.leading, 48)
                        }
                    }
                }
            }
        }
    }
}

extension Color {
    /// Gold, silver and bronze for the top three, nil from 4th. Put .appOnAccent text on them.
    static func medal(forRank rank: Int) -> Color? {
        switch rank {
        case 1: .brandGold
        case 2: .gray
        case 3: .brown
        default: nil
        }
    }
}

/// One player: rank, name, a detail line and the score. Used by StandingsList.
struct StandingRow: View, Identifiable {
    let id: String
    private let rank: Int
    private let name: String
    private let score: Int
    private let detail: String
    private let icon: (name: String, color: Color)?
    /// Points from the last question, shown as "+850".
    private let gained: Int
    private let hasLeft: Bool
    private let isMe: Bool
    private let spokenDetail: String
    private var showsXP = false

    init(standing: PlayerStanding, isMe: Bool = false) {
        let outcome: String
        switch standing.lastOutcome {
        case .correct:
            outcome = "correct"
            icon = ("checkmark.circle.fill", .brandGreen)
        case .wrong:
            outcome = "wrong"
            icon = ("xmark.circle.fill", .appError)
        case .noAnswer:
            outcome = "no answer"
            icon = ("minus.circle", .appTextSecondary)
        }
        id = standing.id
        rank = standing.rank
        name = standing.name
        score = standing.score
        detail = standing.hasLeft ? "Left · \(outcome)" : outcome.capitalized
        gained = standing.lastPoints
        hasLeft = standing.hasLeft
        self.isMe = isMe
        spokenDetail = "last question \(outcome), plus \(standing.lastPoints)\(standing.hasLeft ? ", left the challenge" : "")"
    }

    init(result: PlayerResult, questionCount: Int, isMe: Bool = false) {
        id = result.id
        rank = result.rank
        name = result.name
        score = result.score
        detail = "\(result.correctCount)/\(questionCount) correct"
        icon = nil
        gained = 0
        hasLeft = false
        self.isMe = isMe
        spokenDetail = "\(result.correctCount) of \(questionCount) correct"
    }

    init(ranking: RankedPlayer, isMe: Bool = false) {
        id = ranking.id
        rank = ranking.rank
        name = ranking.player.name
        score = ranking.player.xp
        detail = "Level \(ranking.player.level)"
        icon = nil
        gained = 0
        hasLeft = false
        self.isMe = isMe
        spokenDetail = "level \(ranking.player.level)"
        showsXP = true
    }

    /// Global Rankings use all three medals. Challenge standings use gold, then blue for 2nd and 3rd.
    private var rankFill: Color {
        if showsXP { return Color.medal(forRank: rank) ?? .appFieldFill }
        return rank == 1 ? .brandGold : rank <= 3 ? .brandBlue : .appFieldFill
    }

    private var rankText: Color {
        if rank > 3 { return .appTextPrimary }
        return rank == 1 || showsXP ? .appOnAccent : .white
    }

    var body: some View {
        HStack(spacing: AppSpacing.small + 4) {
            Text("\(rank)")
                .font(.appHeadline.monospacedDigit())
                .foregroundStyle(rankText)
                .frame(width: 32, height: 32)
                .background(Circle().fill(rankFill))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(name)
                        .foregroundStyle(hasLeft ? Color.appTextSecondary : Color.appTextPrimary)
                        .lineLimit(1)
                    if isMe {
                        Text("(You)")
                            .foregroundStyle(Color.brandBlueText)
                            .fixedSize()
                    }
                }
                .font(.appHeadline)
                HStack(spacing: 4) {
                    if let icon {
                        Image(systemName: icon.name)
                            .foregroundStyle(icon.color)
                    }
                    Text(detail)
                        .foregroundStyle(Color.appTextSecondary)
                }
                .font(.appFootnote)
            }
            Spacer(minLength: AppSpacing.small)
            VStack(alignment: .trailing, spacing: 2) {
                Text(showsXP ? "\(score.formatted()) XP" : score.formatted())
                    .font(.appHeadline.monospacedDigit())
                    .foregroundStyle(Color.brandBlueText)
                if gained > 0 {
                    Text("+\(gained.formatted())")
                        .font(.appFootnote.monospacedDigit())
                        .foregroundStyle(Color.brandGreenText)
                }
            }
        }
        .padding(.vertical, AppSpacing.small + 2)
        .background {
            if isMe {
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .fill(Color.brandBlue.opacity(0.14))
                    .padding(.horizontal, -AppSpacing.small)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(rank), \(name)\(isMe ? ", you" : ""), \(score) \(showsXP ? "XP" : "points"), \(spokenDetail)")
    }
}

#Preview("Standings") {
    let standings = [
        PlayerStanding(name: "Lina M.", score: 1_850, correctCount: 2, answeredCount: 2, totalSeconds: 9, rank: 1,
                       lastPoints: 900, lastOutcome: .correct, hasLeft: false, playerId: "u1"),
        PlayerStanding(name: "Noor H.", score: 940, correctCount: 1, answeredCount: 2, totalSeconds: 14, rank: 2,
                       lastPoints: 0, lastOutcome: .wrong, hasLeft: false, playerId: "u2"),
        PlayerStanding(name: "Sami A.", score: 0, correctCount: 0, answeredCount: 0, totalSeconds: 40, rank: 3,
                       lastPoints: 0, lastOutcome: .noAnswer, hasLeft: true, playerId: "u3")
    ]
    ScrollView {
        VStack(spacing: AppSpacing.large) {
            StandingsList(standings: standings)
            StandingsList(standings: standings, currentPlayerID: "u2")
            StandingsList(standings: [])
        }
        .padding(AppSpacing.large)
    }
    .appScreenBackground()
}

#Preview("Final results, dark") {
    ScrollView {
        StandingsList(results: Challenge.samples[3].leaderboard, questionCount: 2, currentPlayerID: "u3")
            .padding(AppSpacing.large)
    }
    .appScreenBackground()
    .preferredColorScheme(.dark)
}
