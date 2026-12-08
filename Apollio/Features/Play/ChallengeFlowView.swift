import SwiftUI

/// Runs one whole challenge: Waiting Room -> Live Question -> Completed -> Final Leaderboard.
/// It only decides which screen is showing. Each screen has its own logic in its view model.
struct ChallengeFlowView: View {
    private enum Stage {
        case waiting
        case live
        case completed(ChallengeResult)
        case leaderboard(ChallengeResult)
    }

    let challenge: Challenge
    let service: any PlayService
    /// Closes the whole flow and returns to the Play screen.
    var onExit: () -> Void

    @State private var stage: Stage = .waiting

    var body: some View {
        switch stage {
        case .waiting:
            WaitingRoomView(challenge: challenge, service: service) {
                stage = .live
            }

        case .live:
            LiveQuestionView(challenge: challenge,
                             service: service,
                             onLeave: onExit,
                             onFinish: { stage = .completed($0) })

        case .completed(let result):
            ChallengeCompletedView(result: result) {
                stage = .leaderboard(result)
            }

        case .leaderboard(let result):
            FinalLeaderboardView(challenge: challenge,
                                 result: result,
                                 service: service,
                                 onHome: onExit)
        }
    }
}
