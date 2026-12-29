//
//  RankingsView.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/12/2026.
//

import SwiftUI

/// Rankings (Feature 10): the top 50 players by XP, with the signed-in player highlighted.
/// Opened from Profile.
struct RankingsView: View {
    @State private var viewModel = RankingsViewModel()
    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services

    var body: some View {
        ScrollView {
            // A ScrollView is only as wide as its content. The full-width stack keeps the empty,
            // error and loading states below from being squeezed while there are no rows.
            VStack(spacing: 0) {
                if let players = viewModel.players, !players.isEmpty {
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        if let message = viewModel.errorMessage {
                            ErrorBanner(message: message)
                        }
                        if let mine = viewModel.myPosition {
                            HostSectionTitle(title: L("Your position"))
                            StandingsList(rankings: [mine], currentPlayerID: mine.id)
                        } else if session.currentUser?.xp == 0 {
                            Text(L("Finish a challenge to earn XP and join the rankings."))
                                .font(.appSubheadline)
                                .foregroundStyle(Color.appTextSecondary)
                        }
                        HostSectionTitle(title: L("Top players"))
                        StandingsList(rankings: players, currentPlayerID: session.currentUser?.id)
                    }
                    .padding(.horizontal, AppSpacing.large)
                    .padding(.vertical, AppSpacing.medium)
                    .readableContentWidth()
                }
            }
            .frame(maxWidth: .infinity)
        }
        .overlay {
            if let players = viewModel.players {
                if players.isEmpty {
                    EmptyStateView(systemImage: "trophy", title: "No rankings yet",
                                   message: L("Finish a challenge to earn XP and be the first on the list."))
                }
            } else if let message = viewModel.errorMessage {
                EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load", message: message,
                               actionTitle: L("Try Again")) { Task { await load() } }
            } else {
                ProgressView()
            }
        }
        .refreshable { await load() }
        .appScreenBackground()
        .appNavigationBar(L("Rankings"))
        .task { await load() }
    }

    private func load() async {
        await viewModel.load(user: session.currentUser, service: services.progress)
    }
}

/// Signs in the demo player, so the preview highlights a row.
private struct RankingsPreview: View {
    @State private var session = SessionManager.preview

    var body: some View {
        NavigationStack { RankingsView().id(session.currentUser?.id) }
            .environment(session)
            .environment(AppServices.preview)
            .task { try? await session.signIn(email: "player@apollio.com", password: "Player123") }
    }
}

#Preview("Light") { RankingsPreview().preferredColorScheme(.light) }
#Preview("Dark") { RankingsPreview().preferredColorScheme(.dark) }
