import SwiftUI

struct LiveQuestionView: View {

    var onLeave: () -> Void
    var onFinish: (ChallengeResult) -> Void

    @State private var viewModel: LiveQuestionViewModel
    @State private var showLeaveAlert = false

    init(
        challenge: Challenge,
        service: any PlayerChallengeService,
        onLeave: @escaping () -> Void,
        onFinish: @escaping (ChallengeResult) -> Void
    ) {
        self.onLeave = onLeave
        self.onFinish = onFinish

        _viewModel = State(
            initialValue: LiveQuestionViewModel(
                challenge: challenge,
                service: service
            )
        )
    }

    var body: some View {
        Group {
            switch viewModel.loadState {

            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .failed:
                EmptyStateView(
                    systemImage: "wifi.exclamationmark",
                    title: L("Couldn't load the questions"),
                    message: L("Check your connection and try again."),
                    actionTitle: L("Try again"),
                    action: {
                        Task { await viewModel.retry() }
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .ready:
                questionContent
            }
        }
        .appScreenBackground()
        .appNavigationBar(viewModel.challenge.title)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ToolbarIconButton(
                    systemImage: "chevron.left",
                    label: L("Leave challenge")
                ) {
                    showLeaveAlert = true
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .alert(
            "Are you sure you want to leave the challenge?",
            isPresented: $showLeaveAlert
        ) {
            Button(L("Cancel"), role: .cancel) {}

            Button(L("Leave"), role: .destructive) {
                Task {
                    await viewModel.leave()
                    onLeave()
                }
            }
        } message: {
            Text(L("Your progress will be saved."))
        }
        .task {
            await viewModel.load()
        }
        .onDisappear {
            viewModel.stop()
        }
        .onChange(of: viewModel.finalResult) { _, result in
            if let result {
                onFinish(result)
            }
        }
        .onChange(of: viewModel.shouldReturnToPlay) { _, shouldReturn in
            if shouldReturn {
                onLeave()
            }
        }
    }

    // MARK: - Question Content

    @ViewBuilder
    private var questionContent: some View {
        if let question = viewModel.question {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.medium) {

                    if let message = viewModel.errorMessage {
                        ErrorBanner(message: message)
                    }

                    HStack {
                        Text(
                            L("QUESTION \(viewModel.index + 1) OF \(viewModel.total)")
                        )
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.brandBlueText)

                        Spacer()

                        if viewModel.hasTimeLimit {
                            Text(L(viewModel.timerText))
                                .font(.appSubheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(viewModel.isTimeWarning ? Color.appError : Color.appTextPrimary)
                        } else {
                            Text(L("No time limit"))
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextSecondary)
                        }
                    }

                    ProgressView(value: viewModel.progress)
                        .tint(Color.appPrimaryButton)

                    Text(question.text)
                        .font(.title2.bold())   // same as the host's live question
                        .foregroundStyle(Color.appTextPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)

                    VStack(spacing: AppSpacing.small + 2) {
                        ForEach(question.options.indices, id: \.self) { i in
                            answerOption(
                                index: i,
                                text: question.options[i]
                            )
                        }
                    }

                    if viewModel.isTimeWarning {
                        Label(L("Only a few seconds left!"), systemImage: "timer")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Color.appError)
                    }

                    feedbackSection

                    if viewModel.isRevealed {
                        standingsSection
                    }
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.medium)
                .readableContentWidth()
            }
        } else if viewModel.isSavingResult {
            savingResult
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.phase == .finished {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(L("Challenge finished"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(viewModel.errorMessage ?? L("Your final result isn't available yet."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appError)
            }
            .padding(AppSpacing.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        } else {
            waitingForQuestion
        }
    }

    // MARK: - Standings

    /// The shared standings (Core/Components/StandingsList.swift), with the player's row highlighted.
    private var standingsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            Text(L(viewModel.standingsTitle))
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)

            StandingsList(
                standings: viewModel.standings,
                currentPlayerID: viewModel.playerID
            )
        }
        .padding(.top, AppSpacing.small)
    }

    // MARK: - Answer Option

    private func answerOption(
        index: Int,
        text: String
    ) -> some View {

        let isSelected = viewModel.selected == index
        let isCorrect = viewModel.revealedAnswerIndex == index

        return Button {
            viewModel.select(index)
        } label: {
            HStack(spacing: AppSpacing.medium) {

                Text(
                    String(
                        UnicodeScalar(UInt8(65 + min(index, 25)))
                    )
                )
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.appTextPrimary)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.appFieldFill)
                )

                Text(L(text))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                Spacer()

                if viewModel.isRevealed && isCorrect {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.brandGreen)
                        .accessibilityLabel("correct answer")
                } else if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.brandBlueText)
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .fill(
                        isCorrect && viewModel.isRevealed
                            ? Color.brandGreen.opacity(0.15)
                            : Color.appSurface
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .stroke(
                        isCorrect && viewModel.isRevealed
                            ? Color.brandGreen
                            : isSelected
                                ? Color.appPrimaryButton
                                : Color.clear,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.appUnfaded)
        .disabled(
            viewModel.phase != .answering ||
            viewModel.isSubmitting
        )
    }

    // MARK: - Feedback

    @ViewBuilder
    private var feedbackSection: some View {
        switch viewModel.phase {

        case .waiting:
            Text(L("Waiting for the host..."))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)

        case .answering:
            Text(L("Choose your answer"))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)

        case .submitted:
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(viewModel.didTimeOut ? L("Time's up! No answer was submitted.") : L("Answer submitted!"))
                    .font(.appHeadline)
                    .foregroundStyle(viewModel.didTimeOut ? Color.appError : Color.brandGreen)

                Text(L("Waiting for the host to reveal the answer."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)

                if viewModel.submitFailed {
                    Button(L("Try again")) {
                        viewModel.retrySubmit()
                    }
                    .foregroundStyle(Color.appError)
                }
            }

        // Finished: keep the last question's feedback until the result screen opens.
        case .revealed,
             .finished where viewModel.isRevealed && viewModel.isSavingResult:
            VStack(alignment: .leading, spacing: 4) {
                if let isCorrect = viewModel.selectedAnswerIsCorrect {
                    Text(isCorrect ? L("Correct answer!") : L("Incorrect answer."))
                        .font(.appHeadline)
                        .foregroundStyle(isCorrect ? Color.brandGreen : Color.appError)
                } else if viewModel.answerWasRejected {
                    Text(L("Your answer wasn't accepted."))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appError)
                } else {
                    // Without a time limit, the host closed the question.
                    Text(viewModel.hasTimeLimit ? L("Time's up! No answer was submitted.") : L("Question closed. No answer was submitted."))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appError)
                }

                Text(viewModel.isSavingResult ? L("Saving your result…") : L("Waiting for the host to continue."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }

        case .finished where viewModel.isSavingResult:
            savingResult

        case .finished:
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(L("Challenge finished"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(viewModel.errorMessage ?? L("Your final result isn't available yet. Please contact the host if this continues."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appError)
            }
        }
    }

    /// Shown while the player's XP is being claimed (ChallengeFlowView.finishChallenge).
    private var savingResult: some View {
        HStack(spacing: AppSpacing.small) {
            ProgressView()
            Text(L("Saving your result…"))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Waiting

    private var waitingForQuestion: some View {
        VStack(spacing: AppSpacing.medium) {
            ProgressView()

            Text(L("Waiting for the host to open the question..."))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
