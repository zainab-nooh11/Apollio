import SwiftUI

/// "Challenges" and "Tournaments" tabs (Figma: ChallengeDiscovery, SearchChallenge, SearchChallenge-NoChallenges).
struct DiscoverChallengesView: View {
    /// Lists the tournaments instead of the challenges.
    let showsTournaments: Bool
    /// Called when the player taps a challenge.
    var onSelect: (Challenge) -> Void
    /// Called when the player taps a tournament.
    var onSelectTournament: (Tournament) -> Void

    @State private var viewModel: DiscoverChallengesViewModel

    init(showsTournaments: Bool,
         service: any PlayerChallengeService,
         tournamentService: any TournamentService,
         playerName: String,
         onSelect: @escaping (Challenge) -> Void,
         onSelectTournament: @escaping (Tournament) -> Void) {
        self.showsTournaments = showsTournaments
        self.onSelect = onSelect
        self.onSelectTournament = onSelectTournament
        _viewModel = State(initialValue: DiscoverChallengesViewModel(
            service: service,
            tournamentService: tournamentService,
            playerName: playerName
        ))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text(showsTournaments
                     ? L("Find a tournament to join. The points from all its challenges are added up to find the winner.")
                     : L("Search for challenges, explore categories, and find available challenges to join!"))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)

                AppSearchBar(text: $viewModel.search)

                // Category chips. Not for tournaments: one can have several categories.
                if !showsTournaments {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: AppSpacing.small) {
                            ForEach(viewModel.categories, id: \.self) { name in
                                CategoryChip(title: name, isSelected: viewModel.category == name) {
                                    viewModel.category = name
                                }
                            }
                        }
                    }
                }

                content
            }
            .padding(.horizontal, AppSpacing.large)
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
        // Challenges may have ended since the last load.
        .onChange(of: showsTournaments) { Task { await viewModel.load(quietly: true) } }
        .alert(L("Couldn't join challenge"), isPresented: $viewModel.showJoinError) {
            Button(L("OK"), role: .cancel) { }
        } message: {
            Text(L(viewModel.joinErrorMessage ?? L("Please try again.")))
        }
    }

    private var loadFailed: Bool { showsTournaments ? viewModel.tournamentsLoadFailed : viewModel.loadFailed }
    private var isEmpty: Bool { showsTournaments ? viewModel.tournamentResults.isEmpty : viewModel.results.isEmpty }

    private var emptyMessage: String {
        if !showsTournaments {
            return L("We couldn't find any challenges matching your search. Try a different keyword.")
        }
        return viewModel.search.isEmpty
            ? L("Public tournaments will appear here.")
            : L("We couldn't find any tournaments matching your search. Try a different keyword.")
    }

    /// Loading, error, empty result or the list of challenges or tournaments.
    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.large)
        } else if loadFailed {
            EmptyStateView(systemImage: "wifi.exclamationmark",
                           title: showsTournaments ? "Couldn't load tournaments" : L("Couldn't load challenges"),
                           message: L("Check your connection and try again."),
                           actionTitle: L("Try again"),
                           action: { Task { await viewModel.load() } })
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.large)
        } else if isEmpty {
            // Figma: "No challenges found" state
            VStack(spacing: AppSpacing.small) {
                // #ICON empty-state icon
                Image(systemName: PlayIcon.noResults)
                    .font(.system(size: 20))
                    .foregroundStyle(Color.brandBlueText)
                    .frame(width: 48, height: 48)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.appSurface))

                Text(showsTournaments ? L("No tournaments found") : L("No challenges found"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                Text(L(emptyMessage))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.large)
        } else if showsTournaments {
            tournamentsSection
        } else {
            challengesSection
        }
    }

    /// Tournaments: 2-3 challenges, the scores are added together.
    private var tournamentsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(L("Tournaments"))
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)

            AppCard {
                VStack(spacing: 0) {
                    ForEach(viewModel.tournamentResults) { tournament in
                        TournamentRow(tournament: tournament) { onSelectTournament(tournament) }
                        if tournament.id != viewModel.tournamentResults.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
            }
        }
    }

    private var challengesSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(L("Challenges"))
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)

            AppCard {
                VStack(spacing: 0) {
                    ForEach(viewModel.results) { challenge in
                        ChallengeRow(
                            challenge: challenge,
                            isJoining: viewModel.joiningChallengeID == challenge.id
                        ) {
                            Task {
                                if let joined = await viewModel.join(challenge) {
                                    onSelect(joined)
                                }
                            }
                        }
                            .reportOnLongPress(ReportTarget(kind: .challenge, id: challenge.id, title: challenge.name),
                                               service: PlayerReporting.service)
                        if challenge.id != viewModel.results.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
            }
        }
    }
}

/// One row in the tournaments list.
private struct TournamentRow: View {
    let tournament: Tournament
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.medium) {
                // #ICON tournament icon
                Image(systemName: PlayIcon.tournament)
                    .foregroundStyle(Color.brandBlueText)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.appFieldFill))

                VStack(alignment: .leading, spacing: 4) {
                    Text(tournament.name)
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)

                    // One text, so it wraps like a sentence instead of in columns.
                    Text("\(tournament.challengeCount) \(L("challenges")) · \(tournament.questionCount) \(L("questions"))")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    StatusBadge(style: tournament.progressStyle)
                        .padding(.top, 2)
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                Image(systemName: "chevron.forward")
                    .font(.footnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            .padding(.vertical, AppSpacing.small)
            .frame(minHeight: 88, alignment: .center)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// One row in the challenges list.

/// One row in the challenges list.

private struct ChallengeRow: View {

    let challenge: Challenge
    var isJoining = false
    let action: () -> Void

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
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)

                    HStack(spacing: 5) {
                        Text(L("\(challenge.questionCount) questions"))
                        Text("·")
                        // Older challenges have no difficulty.
                        if let difficulty = challenge.difficulty {
                            Text(L(difficulty.title))
                            Text("·")
                        }
                        Text(L("\(challenge.players)/\(challenge.maxPlayers) players"))
                    }
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 0)

                if isJoining {
                    ProgressView()
                } else {
                    Image(systemName: "chevron.right")
                        .font(.footnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
            }
            .padding(.vertical, AppSpacing.small)
            .frame(minHeight: 88, alignment: .center)
        }
        // The plain style comes from reportOnLongPress, so a hold doesn't also open the row.
        .disabled(isJoining)
        .accessibilityElement(children: .combine)
    }
}
