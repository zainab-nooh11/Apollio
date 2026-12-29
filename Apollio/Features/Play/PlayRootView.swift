import SwiftUI

private enum PlayMode: String, CaseIterable, Identifiable {
    case join = "Join private challenge"
    case discover = "Discover challenges"
    var id: String { rawValue }
}

/// Root of the Play tab. MainTabView already wraps it in a NavigationStack.
struct PlayRootView: View {
    let service: any PlayService
    @Environment(SessionManager.self) private var session

    @State private var mode: PlayMode = .join
    @State private var selectedChallenge: Challenge?
    @State private var selectedTournament: Tournament?

    private var playerName: String {
        let value = session.currentUser?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "Player" : value
    }

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            Picker("Mode", selection: $mode) {
                ForEach(PlayMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, AppSpacing.large)

            switch mode {
            case .join:
                JoinChallengeView(
                    service: PlayDependencies.playerService,
                    playerName: playerName
                ) { selectedChallenge = $0 }

            case .discover:
                DiscoverChallengesView(
                    service: PlayDependencies.playerService,
                    tournamentService: PlayDependencies.tournamentService,
                    playerName: playerName,
                    onSelect: { selectedChallenge = $0 },
                    onSelectTournament: { selectedTournament = $0 }
                )
            }
        }
        .padding(.top, AppSpacing.small)
        .readableContentWidth()
        .appScreenBackground()
        .appNavigationBar("Play")
        .navigationDestination(item: $selectedChallenge) { challenge in
            ChallengeFlowView(
                challenge: challenge,
                service: service,
                onExit: { selectedChallenge = nil },
                onFinished: {
                    // Back to the challenges, not the code entry. Leaving the join tab also clears its old code.
                    mode = .discover
                    selectedChallenge = nil
                }
            )
        }
        .navigationDestination(item: $selectedTournament) { tournament in
            TournamentDetailView(
                tournament: tournament,
                service: PlayDependencies.tournamentService,
                playService: service,
                playerService: PlayDependencies.playerService,
                playerName: playerName
            )
        }
    }
}

#Preview("Light") {
    NavigationStack { PlayRootView(service: PreviewPlayService()) }
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { PlayRootView(service: PreviewPlayService()) }
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
        .preferredColorScheme(.dark)
}
