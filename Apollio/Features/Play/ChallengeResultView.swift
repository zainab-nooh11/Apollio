import SwiftUI
import Observation

// MARK: - Shared summary (trophy, title, points and the three stat cards)

/// Used by both "Challenge Complete" and "Final Leaderboard".
/// Every value shown here comes from the server result.
private struct ResultSummary: View {
    let title: String
    let result: ChallengeResult
    var currentStreak: Int? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var timeText: String {
        String(format: "%02d:%02d", result.seconds / 60, result.seconds % 60)
    }

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            // #ICON big trophy (Challenge Complete + Final Leaderboard)
            Image(systemName: PlayIcon.resultTrophy)
                .font(.system(size: 30))
                .foregroundStyle(Color.brandGold)
                .frame(width: 72, height: 72)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color.brandGold.opacity(0.15)))
                .accessibilityHidden(true)

            Text(L(title))
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
                .padding(.top, AppSpacing.small)

            Text(result.points.formatted())
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Color.brandBlueText)

            Text(L("POINTS"))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.appTextSecondary)

            statCards
                .padding(.top, AppSpacing.small)

            if let currentStreak {
                Label("\(currentStreak)-day streak", systemImage: "flame.fill")
                    .font(.appSubheadline.weight(.semibold))
                    .foregroundStyle(Color.brandGold)
                    .padding(.top, AppSpacing.small)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Three equal cards, as tall as the tallest one. Stacked at accessibility text sizes.
    private var statCards: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.small + 2))
            : AnyLayout(HStackLayout(spacing: AppSpacing.small + 2))
        return layout {
            StatCard(value: "\(result.correct) / \(result.total)", label: "Correct answers")
            StatCard(value: timeText, label: "Time taken")
            StatCard(value: "+\(result.xp)", label: "XP earned")
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Challenge completed

/// "Challenge Complete" screen (Figma: ChallengeCompleted).
struct ChallengeCompletedView: View {
    let result: ChallengeResult
    var currentStreak: Int? = nil
    /// Called when the player taps "View leaderboard".
    var onViewLeaderboard: () -> Void

    var body: some View {
        ScrollView {
            ResultSummary(title: L("Brilliant work!"), result: result, currentStreak: currentStreak)
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.extraLarge)
                .readableContentWidth()
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: L("View leaderboard"), action: onViewLeaderboard)
                .padding(.horizontal, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
        }
        .appScreenBackground()
        .appNavigationBar(L("Challenge Complete"))
        .navigationBarBackButtonHidden(true)   // The challenge is over, no going back.
        .toolbar(.hidden, for: .tabBar)
    }
}

// MARK: - Final leaderboard

/// Loads the leaderboard and works out the player's rank.
@Observable
@MainActor
final class FinalLeaderboardViewModel {
    let challenge: Challenge
    let result: ChallengeResult

    /// The finished challenge, with the final results the host saved.
    private var completed: Challenge?
    private(set) var isLoading = true
    private(set) var loadFailed = false

    private let service: any PlayService

    init(challenge: Challenge, result: ChallengeResult, service: any PlayService) {
        self.challenge = challenge
        self.result = result
        self.service = service
    }

    var leaderboard: [PlayerResult] { completed?.leaderboard ?? [] }
    var questionCount: Int { completed?.questionCount ?? challenge.questionCount }
    var playerID: String { service.playerID }

    /// The current user's rank (tied players share one), or nil if the leaderboard has not loaded.
    var rank: Int? { leaderboard.first { $0.id == playerID }?.rank }

    var title: String {
        rank.map { L("You placed #\($0)") } ?? L("Final results")
    }

    func load() async {
        isLoading = true
        loadFailed = false
        do {
            completed = try await service.completedChallenge(challenge)
        } catch is CancellationError {
            // The view went away while loading.
        } catch {
            loadFailed = true
        }
        isLoading = false
    }
}

/// "Final Leaderboard" screen (Figma: FinalLeaderboard).
struct FinalLeaderboardView: View {
    /// Called when the player taps "Continue home".
    var onHome: () -> Void

    @State private var viewModel: FinalLeaderboardViewModel

    init(challenge: Challenge, result: ChallengeResult, service: any PlayService,
         onHome: @escaping () -> Void) {
        self.onHome = onHome
        _viewModel = State(initialValue: FinalLeaderboardViewModel(challenge: challenge,
                                                                   result: result,
                                                                   service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                ResultSummary(title: viewModel.title, result: viewModel.result)

                Text(L("Final leaderboard"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                leaderboard
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: L("Continue home"), action: onHome)
                .padding(.horizontal, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
        }
        .appScreenBackground()
        .appNavigationBar(L("Final Leaderboard"))
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .task { await viewModel.load() }
    }

    /// Loading, error or the ranked list. The current user's row is highlighted.
    @ViewBuilder
    private var leaderboard: some View {
        if viewModel.isLoading {
            ProgressView().frame(maxWidth: .infinity)
        } else if viewModel.loadFailed {
            Text(L("Couldn't load the leaderboard."))
                .font(.appFootnote)
                .foregroundStyle(Color.appError)
        } else {
            StandingsList(results: viewModel.leaderboard, questionCount: viewModel.questionCount,
                          currentPlayerID: viewModel.playerID)
        }
    }
}
