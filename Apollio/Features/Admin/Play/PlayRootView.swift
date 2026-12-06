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
    /// The challenge the player joined or picked. Next sprint this opens the Waiting Room.
    @State private var selectedChallenge: Challenge?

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
                DiscoverChallengesView(service: service) { selectedChallenge = $0 }
            }
        }
        .padding(.top, AppSpacing.small)
        .readableContentWidth()
        .appScreenBackground()
        .appNavigationBar("Play")
        // Placeholder until the Waiting Room is built in the next sprint.
        .navigationDestination(item: $selectedChallenge) { challenge in
            ComingSoonView(title: challenge.title)
        }
    }
}

#Preview("Light") { NavigationStack { PlayRootView(service: PreviewPlayService()) }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { PlayRootView(service: PreviewPlayService()) }.preferredColorScheme(.dark) }
