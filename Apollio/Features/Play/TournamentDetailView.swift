import SwiftUI

/// Tournament screen: challenges, combined scores and join-first participation.
struct TournamentDetailView: View {
    @State private var viewModel: TournamentDetailViewModel
    @State private var playingChallenge: Challenge?
    private let playService: any PlayService

    init(
        tournament: Tournament,
        service: any TournamentService,
        playService: any PlayService,
        playerService: any PlayerChallengeService,
        playerName: String
    ) {
        self.playService = playService
        _viewModel = State(initialValue: TournamentDetailViewModel(
            tournament: tournament,
            service: service,
            playerService: playerService,
            playerName: playerName
        ))
    }

    private var tournament: Tournament { viewModel.tournament }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: L("TOURNAMENT"),
                    title: tournament.name,
                    subtitle: "\(tournament.challengeCount) challenges · \(tournament.questionCount) questions · Hosted by \(tournament.hostName)"
                )

                if tournament.isUnavailable {
                    unavailableCard
                } else {
                    progressCard

                    if !tournament.winners.isEmpty { winnerCard }

                    sectionTitle("Challenges")
                    challengesCard

                    sectionTitle("Overall leaderboard")
                    StandingsList(
                        results: tournament.standings,
                        questionCount: tournament.questionCount,
                        currentPlayerID: viewModel.playerID
                    )

                    Text(L("Your points from every challenge are added together. The player with the most points wins."))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }

                if let message = viewModel.errorMessage {
                    Text(L(message))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appError)
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .refreshable { await viewModel.refresh() }
        .safeAreaInset(edge: .bottom) {
            if !tournament.isUnavailable && !viewModel.isHost && tournament.nextChallenge != nil {
                VStack(spacing: AppSpacing.small) {
                    PrimaryButton(
                        title: viewModel.playButtonTitle,
                        isLoading: viewModel.isJoining,
                        isEnabled: viewModel.canPlayNext && !viewModel.isJoining
                    ) {
                        Task {
                            if let joined = await viewModel.joinNextChallenge() {
                                playingChallenge = joined
                            }
                        }
                    }
                    if !viewModel.canPlayNext {
                        Text(L("Waiting for the host to open the next challenge"))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextPrimary)
                    }
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Tournament"))
        .task { await viewModel.refresh() }
        .navigationDestination(item: $playingChallenge) { challenge in
            ChallengeFlowView(
                challenge: challenge,
                service: playService,
                finishedButtonTitle: "Back to Tournament",
                onExit: returnToTournament,
                onFinished: returnToTournament
            )
        }
    }

    private func returnToTournament() {
        playingChallenge = nil
        Task { await viewModel.refresh() }
    }

    private var unavailableCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Label(L("Tournament unavailable"), systemImage: "exclamationmark.circle.fill")
                    .font(.appHeadline)
                    .foregroundStyle(Color.appError)
                Text(L("Fewer than two challenges remain. This tournament has no overall leaderboard or winner."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(L(text))
            .font(.appTitle)
            .foregroundStyle(Color.appTextPrimary)
            .padding(.top, AppSpacing.small)
            .accessibilityAddTraits(.isHeader)
    }

    private var progressCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("\(tournament.completedCount) of \(tournament.challengeCount) challenges completed")
                    .font(.appSubheadline.weight(.semibold))
                    .foregroundStyle(Color.appTextPrimary)
                ProgressView(value: Double(tournament.completedCount), total: Double(max(tournament.challengeCount, 1)))
                    .tint(Color.appPrimaryButton)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var winnerCard: some View {
        let winners = tournament.winners
        let iWon = winners.contains { $0.id == viewModel.playerID }
        let names = winners.map { $0.id == viewModel.playerID ? "\($0.name) (You)" : $0.name }.joined(separator: ", ")

        return AppCard {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: PlayIcon.resultTrophy)
                    .font(.system(size: 26))
                    .foregroundStyle(Color.brandGold)
                    .frame(width: 56, height: 56)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.brandGold.opacity(0.15)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(winners.count > 1 ? "TOURNAMENT WINNERS" : "TOURNAMENT WINNER")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.brandBlueText)
                    Text(iWon ? "You won the tournament!" : names)
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                    Text("\((winners.first?.score ?? 0).formatted()) points in total")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
                Spacer()
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var challengesCard: some View {
        AppCard {
            VStack(spacing: 0) {
                let challenges = tournament.playableChallenges
                ForEach(Array(challenges.enumerated()), id: \.element.id) { index, challenge in
                    TournamentChallengeRow(
                        number: index + 1,
                        challenge: challenge,
                        myScore: tournament.score(of: viewModel.playerID, in: challenge),
                        isNext: challenge.id == tournament.nextChallenge?.id
                    )
                    if index < challenges.count - 1 { Divider().padding(.leading, 48) }
                }
            }
        }
    }
}

private struct TournamentChallengeRow: View {
    let number: Int
    let challenge: Challenge
    let myScore: Int?
    let isNext: Bool

    var body: some View {
        HStack(spacing: AppSpacing.small + 4) {
            Text("\(number)")
                .font(.appHeadline.monospacedDigit())
                .foregroundStyle(isNext ? Color.white : Color.appTextPrimary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(isNext ? Color.brandBlue : Color.appFieldFill))

            VStack(alignment: .leading, spacing: 4) {
                Text(challenge.title)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    StatusBadge(style: challenge.status.badgeStyle)
                    Text("\(challenge.questionCount) questions")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
            }

            Spacer(minLength: AppSpacing.small)

            VStack(alignment: .trailing, spacing: 2) {
                if let myScore {
                    Text(myScore.formatted())
                        .font(.appHeadline.monospacedDigit())
                        .foregroundStyle(Color.brandBlueText)
                    Text(L("Your score"))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                } else if isNext {
                    Text(L("Up next"))
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.brandBlueText)
                }
            }
        }
        .padding(.vertical, AppSpacing.small + 2)
        .accessibilityElement(children: .combine)
    }
}
