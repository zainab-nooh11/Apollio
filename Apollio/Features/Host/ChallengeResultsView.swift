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
            "Completed \($0.formatted(date: .abbreviated, time: .omitted))"
        } ?? "Completed"
        return "\(date) · \(challenge.visibility.title)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.large) {
                header

                HStack(spacing: AppSpacing.small + 4) {
                    SummaryTile(value: "\(leaderboard.count)", label: "Participants")
                    SummaryTile(value: "\(challenge.questionCount)", label: "Questions")
                    SummaryTile(value: leaderboard.first.map { $0.score.formatted() } ?? "–", label: "Top score")
                }

                VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                    HostSectionTitle(title: "Final leaderboard")
                    if leaderboard.isEmpty {
                        AppCard {
                            Text("No player results were recorded for this challenge.")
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

                SecondaryButton(title: "Back to My Challenges") { navigator.returnToMyChallenges() }
                    .padding(.top, AppSpacing.small)
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar("Challenge Results")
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
            Text(completedText)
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
            Text(label)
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
    private var rankTint: Color? {
        switch result.rank {
        case 1: .brandGold
        case 2: .gray
        case 3: .brown
        default: nil
        }
    }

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
                Text("\(result.correctCount)/\(questionCount) correct")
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
