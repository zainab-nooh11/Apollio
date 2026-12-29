import SwiftUI

struct ChallengeFlowView: View {
    private enum Stage {
        case waiting
        case live
        case completed(ChallengeResult)
        case leaderboard
    }

    let challenge: Challenge
    let service: any PlayService
    var onExit: () -> Void

    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services

    @State private var stage: Stage = .waiting
    @State private var latestChallenge: Challenge
    @State private var currentStreak: Int?

    private let playerService: any PlayerChallengeService

    init(challenge: Challenge, service: any PlayService, onExit: @escaping () -> Void) {
        self.challenge = challenge
        self.service = service
        self.onExit = onExit
        self.playerService = PlayDependencies.playerService
        _latestChallenge = State(initialValue: challenge)
    }

    var body: some View {
        Group {
            switch stage {
            case .waiting:
                WaitingRoomView(
                    challenge: challenge,
                    service: playerService,
                    onStart: { stage = .live },
                    onReturnToPlay: onExit
                )

            case .live:
                LiveQuestionView(
                    challenge: challenge,
                    service: playerService,
                    onLeave: onExit,
                    onFinish: { result in
                        Task { await finishChallenge(with: result) }
                    }
                )

            case .completed(let result):
                ChallengeCompletedView(result: result, currentStreak: currentStreak) {
                    stage = .leaderboard
                }

            case .leaderboard:
                finalLeaderboard
            }
        }
        .task { await listenForChallengeUpdates() }
    }

    /// Claim the host-saved result once, refresh SessionManager, then show the new streak.
    private func finishChallenge(with result: ChallengeResult) async {
        if let user = session.currentUser {
            do {
                if let updated = try await services.progress.claimResults(for: user) {
                    session.showProgress(from: updated)
                }
            } catch {
                // The result screen still shows the server-calculated XP from the challenge.
            }
            currentStreak = session.currentUser?.currentStreak() ?? user.currentStreak()
        }
        stage = .completed(result)
    }

    private var finalLeaderboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text(L("Leaderboard"))
                    .font(.appTitle)
                    .foregroundStyle(Color.appTextPrimary)

                StandingsList(
                    results: latestChallenge.leaderboard,
                    questionCount: latestChallenge.questionCount,
                    currentPlayerID: playerService.playerID
                )
            }
            .padding(AppSpacing.large)
        }
        // Always reachable, however many players are listed.
        .safeAreaBar(edge: .bottom) {
            PrimaryButton(title: L("Leave Challenge"), action: onExit)
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.small)
        }
        .appScreenBackground()
        .appNavigationBar(L("Final Leaderboard"))
        .navigationBarBackButtonHidden(true)
    }

    private func listenForChallengeUpdates() async {
        do {
            for try await updated in playerService.challengeUpdates(for: challenge.id) {
                latestChallenge = updated
            }
        } catch {
            print("Challenge updates error: \(error)")
        }
    }
}
