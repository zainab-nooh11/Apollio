import SwiftUI

/// Waiting room (Figma: WaitingRoom and WaitingRoom-AllReady).
struct WaitingRoomView: View {
    var onStart: () -> Void
    var onReturnToPlay: () -> Void

    @State private var viewModel: WaitingRoomViewModel
    @State private var showLeaveAlert = false
    @State private var showDeletedAlert = false

    init(
        challenge: Challenge,
        service: any PlayerChallengeService,
        onStart: @escaping () -> Void,
        onReturnToPlay: @escaping () -> Void
    ) {
        self.onStart = onStart
        self.onReturnToPlay = onReturnToPlay
        _viewModel = State(initialValue: WaitingRoomViewModel(challenge: challenge, service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: viewModel.challenge.title,
                    subtitle: viewModel.subtitle
                )

                AppCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("CHALLENGE CODE"))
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

                Text(L("Players · \(viewModel.readyCount)/\(viewModel.participants.count) ready"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                playerList

                if let message = viewModel.errorMessage {
                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        Text(L(message))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appError)
                        if !viewModel.shouldReturnToPlay {
                            Button(L("Try again")) { viewModel.retry() }
                                .font(.appFootnote.weight(.semibold))
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.small) {
                PrimaryButton(
                    title: viewModel.buttonTitle,
                    isLoading: viewModel.isReadyLoading,
                    isEnabled: viewModel.canPressReady
                ) {
                    Task {
                        await viewModel.imReady()
                    }
                }
                Text(L("Waiting for the host to start the challenge"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.medium)
        }
        .appScreenBackground()
        .appNavigationBar(L("Waiting Room"))
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ToolbarIconButton(systemImage: "chevron.left", label: "Leave waiting room") {
                    showLeaveAlert = true
                }
            }
        }
        .confirmationDialog(L("Leave this waiting room?"), isPresented: $showLeaveAlert, titleVisibility: .visible) {
            Button(L("Stay"), role: .cancel) { }
            Button(L("Leave"), role: .destructive) {
                Task {
                    await viewModel.leaveRoom()
                    onReturnToPlay()
                }
            }
        } message: {
            Text(L("You will be removed from the player list."))
        }
        .alert(L("Challenge unavailable"), isPresented: $showDeletedAlert) {
            Button(L("Back to Play"), role: .cancel) { onReturnToPlay() }
        } message: {
            Text(L(viewModel.errorMessage ?? L("The host deleted this challenge.")))
        }
        .onAppear { viewModel.start() }
        .onDisappear {
            viewModel.stop()
            Task { await viewModel.leaveRoom() }
        }
        .onChange(of: viewModel.hasStarted) { _, started in
            if started { onStart() }
        }
        .onChange(of: viewModel.shouldReturnToPlay) { _, shouldReturn in
            if shouldReturn { showDeletedAlert = true }
        }
    }

    @ViewBuilder
    private var playerList: some View {
        if viewModel.isLoading {
            AppCard {
                HStack(spacing: AppSpacing.small) {
                    ProgressView()
                    Text(L("Loading players..."))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.medium)
            }
        } else if viewModel.errorMessage != nil && viewModel.participants.isEmpty {
            AppCard {
                VStack(spacing: AppSpacing.small) {
                    Text(L("Couldn't load the players"))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                    Button(L("Try again")) { viewModel.retry() }
                        .font(.appSubheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.medium)
            }
        } else if viewModel.participants.isEmpty {
            AppCard {
                Text(L("No players have joined yet."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppSpacing.medium)
            }
        } else {
            AppCard {
                VStack(spacing: 0) {
                    ForEach(viewModel.participants) { player in
                        ParticipantRow(player: player)
                            .reportOnLongPress(
                                ReportTarget(kind: .user, id: player.id, title: player.name),
                                service: PlayerReporting.service,
                                isEnabled: !player.isMe
                            )
                        if player.id != viewModel.participants.last?.id { Divider() }
                    }
                }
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
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.appFieldFill))

            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(player.isReady ? L("Ready to play") : L("Joining room…"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(player.isReady ? L("Ready") : L("Waiting"))
                .font(.appFootnote)
                .foregroundStyle(player.isReady ? Color.brandGreen : Color.appTextSecondary)
        }
        .padding(.vertical, AppSpacing.small)
        .frame(minHeight: 64, alignment: .center)
        .accessibilityElement(children: .combine)
    }
}
