import SwiftUI

/// "Discover challenges" tab (Figma: ChallengeDiscovery, SearchChallenge, SearchChallenge-NoChallenges).
struct DiscoverChallengesView: View {
    /// Called when the player taps a challenge.
    var onSelect: (Challenge) -> Void

    @State private var viewModel: DiscoverChallengesViewModel

    init(service: any PlayerChallengeService, onSelect: @escaping (Challenge) -> Void) {
        self.onSelect = onSelect
        _viewModel = State(initialValue: DiscoverChallengesViewModel(service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("Search for challenges, explore categories, and find available challenges to join!")
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)

                AppSearchBar(text: $viewModel.search)

                // Category chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.small) {
                        ForEach(viewModel.categories, id: \.self) { name in
                            CategoryChip(title: name, isSelected: viewModel.category == name) {
                                viewModel.category = name
                            }
                        }
                    }
                }

                Text("Challenges")
                    .font(.appTitle)
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)

                content
            }
            .padding(.horizontal, AppSpacing.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await viewModel.load() }
    }

    /// Loading, error, empty result or the list of challenges.
    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.large)
        } else if viewModel.loadFailed {
            EmptyStateView(systemImage: "wifi.exclamationmark",
                           title: "Couldn't load challenges",
                           message: "Check your connection and try again.")
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.large)
        } else if viewModel.results.isEmpty {
            // Figma: "No challenges found" state
            VStack(spacing: AppSpacing.small) {
                // #ICON empty-state icon
                Image(systemName: PlayIcon.noResults)
                    .font(.system(size: 20))
                    .foregroundStyle(Color.brandBlueText)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.appSurface))

                Text("No challenges found")
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                Text("We couldn't find any challenges matching your search. Try a different keyword.")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.large)
        } else {
            AppCard {
                VStack(spacing: 0) {
                    ForEach(viewModel.results) { challenge in
                        ChallengeRow(challenge: challenge) { onSelect(challenge) }
                        if challenge.id != viewModel.results.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
            }
        }
    }
}

/// One row in the challenges list.

/// One row in the challenges list.

private struct ChallengeRow: View {

    let challenge: Challenge
    let action: () -> Void

    @State private var sampleDifficulty =
        ["Easy", "Medium", "Hard"].randomElement() ?? "Easy"

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: AppSpacing.medium) {

                Image(systemName: PlayIcon.challenge)
                    .foregroundStyle(Color.brandGold)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.appFieldFill)
                    )

                VStack(alignment: .leading, spacing: 4) {

                    Text(challenge.title)
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)

                    HStack(spacing: 5) {
                        Text("\(challenge.questionCount) questions")
                        Text("·")
                        Text(sampleDifficulty)
                        Text("·")
                        Text("\(challenge.players)/\(challenge.maxPlayers) players")
                    }
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            .padding(.vertical, AppSpacing.small)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
