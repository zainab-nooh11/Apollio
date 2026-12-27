
import SwiftUI

/// Waiting room (Figma: WaitingRoom and WaitingRoom-AllReady).
struct WaitingRoomView: View {

    var onStart: () -> Void

    @State private var viewModel: WaitingRoomViewModel

    init(
        challenge: Challenge,
        service: any PlayerChallengeService,
        onStart: @escaping () -> Void
    ) {
        self.onStart = onStart

        _viewModel = State(
            initialValue: WaitingRoomViewModel(
                challenge: challenge,
                service: service
            )
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {

                ScreenHeader(
                    eyebrow: "LIVE ROOM · \(viewModel.challenge.isPublic ? "PUBLIC" : "PRIVATE")",
                    title: viewModel.challenge.title,
                    subtitle: viewModel.subtitle
                )

                // Challenge code card
                AppCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("CHALLENGE CODE")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color.brandBlueText)

                            Text(viewModel.challenge.displayCode)
                                .font(.appLargeTitle)
                                .foregroundStyle(Color.appTextPrimary)
                        }

                        Spacer()

                        Image(systemName: PlayIcon.players)
                            .foregroundStyle(Color.brandBlueText)
                    }
                }

                Text("Players · \(viewModel.readyCount)/\(viewModel.participants.count) ready")
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                // Player list
                AppCard {
                    VStack(spacing: 0) {
                        ForEach(viewModel.participants) { player in
                            ParticipantRow(player: player)
                                .reportOnLongPress(ReportTarget(kind: .user, id: player.id, title: player.name),
                                                   service: PlayerReporting.service,
                                                   isEnabled: !player.isMe)
                            if player.id != viewModel.participants.last?.id {
                                Divider()
                            }
                        }
                    }
                }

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

        // Ready button pinned at the bottom
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.small) {

                PrimaryButton(
                    title: viewModel.buttonTitle,
                    isEnabled: viewModel.canPressReady
                ) {
                    Task {
                        await viewModel.imReady()
                    }
                }

                Text("Waiting for the host to start the challenge")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.medium)
        }

        .appScreenBackground()
        .appNavigationBar("Waiting Room")
        .toolbar(.hidden, for: .tabBar)

        .onAppear {
            viewModel.start()
        }

        .onDisappear {
            viewModel.stop()
            Task { await viewModel.leaveRoom() }
        }

        // Move to the first question when the host starts.
        .onChange(of: viewModel.hasStarted) { _, started in
            if started {
                onStart()
            }
        }
    }
}

/// One player row (avatar, name, status).
private struct ParticipantRow: View {

    let player: Participant

    var body: some View {
        HStack(spacing: AppSpacing.medium) {

            Image(systemName: PlayIcon.player)
                .foregroundStyle(Color.brandBlueText)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.appFieldFill)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                Text(player.isReady ? "Ready to play" : "Joining room…")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }

            Spacer()

            Text(player.isReady ? "Ready" : "Waiting")
                .font(.appFootnote)
                .foregroundStyle(
                    player.isReady
                    ? Color.brandGreen
                    : Color.appTextSecondary
                )
        }
        .padding(.vertical, AppSpacing.small)
        .accessibilityElement(children: .combine)
    }
}
