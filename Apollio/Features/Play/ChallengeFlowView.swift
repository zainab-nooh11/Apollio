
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

    @State private var stage: Stage = .waiting
    @State private var latestChallenge: Challenge

    private let playerService: any PlayerChallengeService

    init(
        challenge: Challenge,
        service: any PlayService,
        onExit: @escaping () -> Void
    ) {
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
                    service: playerService
                ) {
                    stage = .live
                }

            case .live:
                LiveQuestionView(
                    challenge: challenge,
                    service: playerService,
                    onLeave: onExit,
                    onFinish: { result in
                        stage = .completed(result)
                    }
                )

            case .completed(let result):
                ChallengeCompletedView(result: result) {
                    stage = .leaderboard
                }

            case .leaderboard:
                finalLeaderboard
            }
        }
        .task {
            await listenForChallengeUpdates()
        }
    }

    private var finalLeaderboard: some View {
        VStack(spacing: 16) {
            Text("Leaderboard")
                .font(.largeTitle.bold())

            if latestChallenge.leaderboard.isEmpty {
                Text("No results available yet.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(latestChallenge.leaderboard) { player in
                    HStack {
                        Text("#\(player.rank)")
                            .fontWeight(.bold)

                        Text(player.name)

                        Spacer()

                        Text("\(player.score) pts")
                            .fontWeight(.semibold)

                        if player.playerId == playerService.playerID {
                            Text("You")
                                .font(.caption.bold())
                                .foregroundStyle(.blue)
                        }
                    }
                    .padding()
                    .background(.secondary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }

            Button("Leave Challenge", action: onExit)
                .padding(.top)
        }
        .padding()
    }

    private func listenForChallengeUpdates() async {
        do {
            for try await updated in playerService.challengeUpdates(
                for: challenge.id
            ) {
                latestChallenge = updated
            }
        } catch {
            print("Challenge updates error: \(error)")
        }
    }
}
