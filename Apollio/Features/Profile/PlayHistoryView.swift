//
//  PlayHistoryView.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import SwiftUI

/// Challenge History (Feature 10): the player's latest 50 finished challenges.
struct PlayHistoryView: View {
    @State private var viewModel = PlayHistoryViewModel(limit: 50)
    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services

    var body: some View {
        List {
            if let plays = viewModel.plays, !plays.isEmpty {
                ForEach(plays) { play in
                    PlayRecordRow(play: play)
                        .padding(.vertical, 4)
                        .listRowBackground(Color.appSurface)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .overlay {
            if let message = viewModel.errorMessage, viewModel.plays == nil {
                EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load", message: message,
                               actionTitle: L("Try Again")) { Task { await load() } }
            } else if let plays = viewModel.plays {
                if plays.isEmpty {
                    EmptyStateView(systemImage: "clock.arrow.circlepath", title: "No plays yet",
                                   message: L("Challenges you finish will appear here."))
                }
            } else {
                ProgressView()
            }
        }
        .refreshable { await load() }
        .appScreenBackground()
        .appNavigationBar(L("Challenge History"))
        .task { await load() }
    }

    private func load() async {
        _ = await viewModel.load(session: session, service: services.progress)
    }
}

/// Signs in the demo player, so the preview shows a history.
#Preview {
    @Previewable @State var session = SessionManager.preview
    NavigationStack { PlayHistoryView().id(session.currentUser?.id) }
        .environment(session)
        .environment(AppServices.preview)
        .task { try? await session.signIn(email: "player@apollio.com", password: "Player123") }
}
