import SwiftUI

/// Tournament screen: its challenges, the player's progress, the overall leaderboard
/// (scores of all challenges added together) and the winner at the end.
struct TournamentDetailView: View {
    @State private var viewModel: TournamentDetailViewModel
    /// The challenge the player is playing now. Setting it opens the challenge flow.
    @State private var playingChallenge: Challenge?

    /// Used to run each challenge with the normal challenge flow.
    private let playService: any PlayService

    init(tournament: Tournament, service: any TournamentService, playService: any PlayService) {
        self.playService = playService
        _viewModel = State(initialValue: TournamentDetailViewModel(tournament: tournament, service: service))
    }

    private var tournament: Tournament { viewModel.tournament }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: "TOURNAMENT",
                             title: tournament.name,
                             subtitle: "\(tournament.challengeCount) challenges · \(tournament.questionCount) questions · Hosted by \(tournament.hostName)")

                progressCard

                if !tournament.winners.isEmpty {
                    winnerCard
                }

                sectionTitle("Challenges")
                challengesCard

                sectionTitle("Overall leaderboard")
                StandingsList(results: tournament.standings,
                              questionCount: tournament.questionCount,
                              currentPlayerID: viewModel.playerID)

                Text("Your points from every challenge are added together. The player with the most points wins.")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)

                if let message = viewModel.errorMessage {
                    Text(message)
                        .font(.appFootnote)
                        .foregroundStyle(Color.appError)
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .refreshable { await viewModel.refresh() }
        // Play button pinned at the bottom, like the other Play screens.
        .safeAreaInset(edge: .bottom) {
            if tournament.nextChallenge != nil {
                VStack(spacing: AppSpacing.small) {
                    PrimaryButton(title: viewModel.playButtonTitle, isEnabled: viewModel.canPlayNext) {
                        playingChallenge = tournament.nextChallenge
                    }
                    if !viewModel.canPlayNext {
                        Text("Waiting for the host to open the next challenge")
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextPrimary)
                    }
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
            }
        }
        .appScreenBackground()
        .appNavigationBar("Tournament")
        .task { await viewModel.refresh() }
        // The normal flow: Waiting Room -> Live Question -> Completed -> Leaderboard.
        .navigationDestination(item: $playingChallenge) { challenge in
            ChallengeFlowView(challenge: challenge, service: playService) {
                playingChallenge = nil          // back to the tournament
                Task { await viewModel.refresh() }
            }
        }
    }

    // MARK: Sections

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.appTitle)
            .foregroundStyle(Color.appTextPrimary)
            .padding(.top, AppSpacing.small)
            .accessibilityAddTraits(.isHeader)
    }

    /// "2 of 3 challenges completed" with a progress bar.
    private var progressCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("\(tournament.completedCount) of \(tournament.challengeCount) challenges completed")
                    .font(.appSubheadline.weight(.semibold))
                    .foregroundStyle(Color.appTextPrimary)

                ProgressView(value: Double(tournament.completedCount),
                             total: Double(max(tournament.challengeCount, 1)))
                    .tint(Color.appPrimaryButton)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Shown when every challenge is completed.
    private var winnerCard: some View {
        let winners = tournament.winners
        let iWon = winners.contains { $0.id == viewModel.playerID }
        let names = winners.map { $0.id == viewModel.playerID ? "\($0.name) (You)" : $0.name }
            .joined(separator: ", ")

        return AppCard {
            HStack(spacing: AppSpacing.medium) {
                // #ICON tournament winner trophy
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

    /// The challenges in play order, each with its status and the player's own score.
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
                    if index < challenges.count - 1 {
                        Divider().padding(.leading, 48)
                    }
                }
            }
        }
    }
}

// MARK: - Challenge row

/// One challenge of the tournament: number, name, status and the player's score.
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
                    Text("Your score")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                } else if isNext {
                    Text("Up next")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.brandBlueText)
                }
            }
        }
        .padding(.vertical, AppSpacing.small + 2)
        .accessibilityElement(children: .combine)
    }
}


#Preview("Tournament, in progress") {
    NavigationStack {
        TournamentDetailView(
            tournament: PreviewTournamentService.samples[0],
            service: PreviewTournamentService(),
            playService: PreviewPlayService())
    }
}

#Preview("Tournament, finished, dark") {
    NavigationStack {
        TournamentDetailView(
            tournament: PreviewTournamentService.samples[2],
            service: PreviewTournamentService(),
            playService: PreviewPlayService())
    }
    .preferredColorScheme(.dark)
}
