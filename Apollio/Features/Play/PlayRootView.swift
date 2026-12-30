import SwiftUI

private enum PlayMode: String, CaseIterable, Identifiable {
    case join = "Join by Code"
    case challenges = "Challenges"
    case tournaments = "Tournaments"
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
                ForEach(PlayMode.allCases) { Text(L($0.rawValue)).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, AppSpacing.large)

            switch mode {
            case .join:
                JoinChallengeView(
                    service: PlayDependencies.playerService,
                    playerName: playerName
                ) { selectedChallenge = $0 }

            // One case, so switching between them keeps the search and the list while it updates.
            case .challenges, .tournaments:
                DiscoverChallengesView(
                    showsTournaments: mode == .tournaments,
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
                    // Back to the challenges, not the code entry.
                    mode = .challenges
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
