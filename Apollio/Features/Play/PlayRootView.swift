import SwiftUI

private enum PlayMode: String, CaseIterable, Identifiable {
    case join = "Join private challenge"
    case discover = "Discover challenges"
    var id: String { rawValue }
}

/// Root of the Play tab. MainTabView already wraps it in a NavigationStack.
struct PlayRootView: View {
    /// Data source, injected from outside (the views never create their own data).
    let service: any PlayService

    @State private var mode: PlayMode = .join
    /// The challenge the player joined or picked. Setting it opens the challenge flow.
    @State private var selectedChallenge: Challenge?
    /// The tournament the player picked in Discover. Setting it opens the tournament screen.
    @State private var selectedTournament: Tournament?

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            // Two modes: Join private challenge / Discover challenges
            Picker("Mode", selection: $mode) {
                ForEach(PlayMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, AppSpacing.large)

            switch mode {
            case .join:
                JoinChallengeView(service: service) { selectedChallenge = $0 }
            case .discover:
                DiscoverChallengesView(
                    service: PlayDependencies.playerService,
                    tournamentService: PlayDependencies.tournamentService,
                    onSelect: { selectedChallenge = $0 },
                    onSelectTournament: { selectedTournament = $0 }
                )
            }
        }
        .padding(.top, AppSpacing.small)
        .readableContentWidth()
        .appScreenBackground()
        .appNavigationBar("Play")
        // Waiting Room -> Live Question -> Completed -> Leaderboard all live inside one flow.
        .navigationDestination(item: $selectedChallenge) { challenge in
            ChallengeFlowView(
                challenge: challenge,
                service: service
            ) {
                selectedChallenge = nil
            }
        }
        // Tournament: its challenges, the overall leaderboard and the winner.
        .navigationDestination(item: $selectedTournament) { tournament in
            TournamentDetailView(
                tournament: tournament,
                service: PlayDependencies.tournamentService,
                playService: service
            )
        }
    }
}

#Preview("Light") { NavigationStack { PlayRootView(service: PreviewPlayService()) }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { PlayRootView(service: PreviewPlayService()) }.preferredColorScheme(.dark) }
