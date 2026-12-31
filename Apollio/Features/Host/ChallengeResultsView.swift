//
//  ChallengeResultsView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// Challenge Results for the host (Figma: ChallengeResults; Design Document p.27).
/// The host doesn't play, so instead of Figma's personal score tiles it shows the
/// challenge summary and the final leaderboard. Display only: completed results never change.
struct ChallengeResultsView: View {
    let challenge: Challenge

    @Environment(HostNavigator.self) private var navigator

    private var leaderboard: [PlayerResult] { challenge.leaderboard }

    private var completedText: String {
        let date = (challenge.endedAt ?? challenge.createdAt).map {
            L("Completed \($0.formatted(date: .abbreviated, time: .omitted))")
        } ?? "Completed"
        return "\(date) · \(challenge.visibility.title)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.large) {
                header

                HStack(spacing: AppSpacing.small + 4) {
                    SummaryTile(value: "\(leaderboard.count)", label: L("Participants"))
                    SummaryTile(value: "\(challenge.questionCount)", label: L("Questions"))
                    SummaryTile(value: leaderboard.first.map { $0.score.formatted() } ?? "–", label: L("Top score"))
                }

                VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                    HostSectionTitle(title: L("Final leaderboard"))
                    if leaderboard.isEmpty {
                        AppCard {
                            Text(L("No player results were recorded for this challenge."))
                                .font(.appSubheadline)
                                .foregroundStyle(Color.appTextSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, AppSpacing.small)
                        }
                    } else {
                        AppCard {
                            LazyVStack(spacing: 0) {
                                ForEach(leaderboard) { result in
                                    LeaderboardRow(result: result, questionCount: challenge.questionCount)
                                    if result.id != leaderboard.last?.id {
                                        Divider().padding(.leading, 48)
                                    }
                                }
                            }
                        }
                    }
                }

                backButton
                    .padding(.top, AppSpacing.small)
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Challenge Results"))
    }

    /// Goes back to where the host opened the challenge: its tournament, or My Challenges
    /// (even if the challenge is in a tournament).
    @ViewBuilder
    private var backButton: some View {
        if let tournament = navigator.openTournament(with: challenge.id) {
            PrimaryButton(title: L("Back to Tournament")) { navigator.returnToTournament(tournament) }
        } else {
            SecondaryButton(title: L("Back to My Challenges")) { navigator.returnToMyChallenges() }
        }
    }

    private var header: some View {
        VStack(spacing: AppSpacing.small) {
            HostIconTile(systemImage: "trophy", tint: .brandGold, size: 72)
                .padding(.bottom, 4)
            Text(challenge.name)
                .font(.title2.bold())
                .foregroundStyle(Color.appTextPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)
            Text(L(completedText))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
            StatusBadge(style: .completed)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SummaryTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())
                .monospacedDigit()
                .foregroundStyle(Color.appTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(L(label))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppSpacing.small)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appSurface))
        .appCardShadow()
        .accessibilityElement(children: .combine)
    }
}

private struct LeaderboardRow: View {
    let result: PlayerResult
    let questionCount: Int

    /// Gold, silver and bronze for the podium.
    private var rankTint: Color? { .medal(forRank: result.rank) }

    var body: some View {
        HStack(spacing: AppSpacing.small + 4) {
            Text("\(result.rank)")
                .font(.appHeadline.monospacedDigit())
                .foregroundStyle(rankTint == nil ? Color.appTextPrimary : Color.appOnAccent)
                .frame(width: 32, height: 32)
                .background(Circle().fill(rankTint ?? Color.appFieldFill))
            VStack(alignment: .leading, spacing: 2) {
                Text(result.name)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L("\(result.correctCount)/\(questionCount) correct"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            Spacer()
            Text(result.score.formatted())
                .font(.appHeadline.monospacedDigit())
                .foregroundStyle(Color.brandBlueText)
        }
        .padding(.vertical, AppSpacing.small + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(result.rank), \(result.name), \(result.score) points, \(result.correctCount) of \(questionCount) correct")
    }
}

#Preview("Light") {
    NavigationStack { ChallengeResultsView(challenge: Challenge.samples[3]) }
        .environment(HostNavigator())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { ChallengeResultsView(challenge: Challenge.samples[3]) }
        .environment(HostNavigator())
        .preferredColorScheme(.dark)
}
