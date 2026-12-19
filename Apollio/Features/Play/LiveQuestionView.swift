import SwiftUI

/// Live question screen (Figma: LiveQuestion, -Correct, -Wrong, TimesUp).
struct LiveQuestionView: View {
    /// Called after the player confirms leaving (progress is lost).
    var onLeave: () -> Void
    /// Called with the server result after the last question.
    var onFinish: (ChallengeResult) -> Void

    @State private var viewModel: LiveQuestionViewModel
    @State private var showLeaveAlert = false
    @State private var scrollPosition = ScrollPosition(edge: .top)

    init(challenge: Challenge, service: any PlayService,
         onLeave: @escaping () -> Void, onFinish: @escaping (ChallengeResult) -> Void) {
        self.onLeave = onLeave
        self.onFinish = onFinish
        _viewModel = State(initialValue: LiveQuestionViewModel(challenge: challenge, service: service))
    }

    var body: some View {
        Group {
            switch viewModel.loadState {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed:
                EmptyStateView(systemImage: "wifi.exclamationmark",
                               title: "Couldn't load the questions",
                               message: "Check your connection and try again.")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .ready:
                if let question = viewModel.question {
                    questionContent(question)
                }
            }
        }
        .appScreenBackground()
        .appNavigationBar(viewModel.challenge.title)
        // Custom back button: leaving a live challenge needs a confirmation.
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ToolbarIconButton(systemImage: "chevron.left", label: "Leave challenge") {
                    showLeaveAlert = true
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        // Figma: "Are you sure you want to leave the challenge?" dialog
        .alert("Are you sure you want to leave the challenge?", isPresented: $showLeaveAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Leave", role: .destructive) {
                viewModel.stop()
                onLeave()
            }
        } message: {
            Text("Your progress will be lost.")
        }
        .task { await viewModel.load() }
        .onDisappear { viewModel.stop() }
    }

    // MARK: Question content

    @ViewBuilder
    private func questionContent(_ question: QuizQuestion) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                // "QUESTION 3 OF 10" and the timer
                HStack {
                    Text("QUESTION \(viewModel.index + 1) OF \(viewModel.total)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.brandBlueText)
                    Spacer()
                    Text(viewModel.timerText)
                        .font(.appSubheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(viewModel.phase == .timeUp ? Color.appError : Color.appTextPrimary)
                }

                ProgressView(value: viewModel.progress)
                    .tint(Color.appPrimaryButton)

                // Topic on the left, difficulty level on the right
                Text(question.topic)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.brandBlueText)
                    .padding(.top, AppSpacing.small)
                 
                Text(question.text)
                    .font(.appLargeTitle)
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)

                // Answer options
                VStack(spacing: AppSpacing.small + 2) {
                    ForEach(question.options.indices, id: \.self) { i in
                        OptionRow(letter: letter(for: i),
                                  text: question.options[i],
                                  style: style(for: i, in: question)) {
                            viewModel.select(i)
                        }
                    }
                }
                .padding(.top, AppSpacing.small)

                // Correct / Wrong / Time's up message
                FeedbackBanner(phase: viewModel.phase,
                               correctAnswer: question.options[question.correctIndex])

                if viewModel.isAnswered {
                    standingsSection
                        .task(id: viewModel.index) { await viewModel.loadStandings() }
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollPosition($scrollPosition)
        // Continue can be tapped from far down the standings: start each question at the top.
        .onChange(of: viewModel.index) { scrollPosition.scrollTo(edge: .top) }
        // A bar, so Continue stays in reach below the standings without covering them.
        .safeAreaBar(edge: .bottom) {
            if viewModel.isAnswered { continueBar }
        }
    }

    /// The shared standings (Core/Components/StandingsList.swift), with the player's row highlighted.
    private var standingsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            Text(viewModel.standingsTitle)
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
            if let standings = viewModel.standings {
                StandingsList(standings: standings, currentPlayerID: viewModel.playerID)
            } else if viewModel.standingsFailed {
                Text("Couldn't load the standings.")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appError)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .padding(.top, AppSpacing.small)
    }

    private var continueBar: some View {
        VStack(spacing: AppSpacing.small) {
            if viewModel.submitFailed {
                Text("Couldn't submit your answers. Tap Continue to try again.")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appError)
            }
            PrimaryButton(title: "Continue", isLoading: viewModel.isSubmitting) {
                Task {
                    if let result = await viewModel.advance() { onFinish(result) }
                }
            }
        }
        .padding(.horizontal, AppSpacing.large)
        .padding(.vertical, AppSpacing.small)
        .readableContentWidth()
    }

    /// A, B, C, D...
    private func letter(for index: Int) -> String {
        String(UnicodeScalar(UInt8(65 + min(index, 25))))
    }

    /// How an option should look after the player answered.
    private func style(for i: Int, in question: QuizQuestion) -> OptionRow.Style {
        guard viewModel.isAnswered else { return .normal }
        // The correct option is green (not when time ran out: Figma shows only the banner then).
        if i == question.correctIndex && viewModel.phase != .timeUp { return .correct }
        // The option the player picked, when it was wrong.
        if viewModel.selected == i { return .wrong }
        return .normal
    }
}

// MARK: - Difficulty badge

/// Easy (green), Medium (gold) or Hard (red).
private struct DifficultyBadge: View {
    let difficulty: Difficulty

    private var tint: Color {
        switch difficulty {
        case .easy:   Color.brandGreen
        case .medium: Color.brandGold
        case .hard:   Color.appError
        }
    }

    var body: some View {
        Text(difficulty.title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(tint.opacity(0.15)))
            .accessibilityLabel("Difficulty: \(difficulty.title)")
    }
}

// MARK: - Option row

/// One answer option (letter badge, text, check or cross).
private struct OptionRow: View {
    enum Style { case normal, correct, wrong }

    let letter: String
    let text: String
    let style: Style
    let action: () -> Void

    private var tint: Color {
        switch style {
        case .normal:  Color.appFieldFill
        case .correct: Color.brandGreen
        case .wrong:   Color.appError
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.medium) {
                Text(letter)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(style == .normal ? Color.appTextPrimary : Color.white)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8).fill(tint))

                Text(text)
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Spacer()

                if style == .correct { Image(systemName: "checkmark").foregroundStyle(Color.brandGreen) }
                if style == .wrong { Image(systemName: "xmark").foregroundStyle(Color.appError) }
            }
            .padding(.horizontal, AppSpacing.medium)
            .frame(minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .fill(style == .normal ? Color.appSurface : tint.opacity(0.18))
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .stroke(style == .normal ? Color.clear : tint, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(letter), \(text)")
    }
}

// MARK: - Feedback banner

/// The message under the options: "Correct Answer!", "Wrong Answer" or "Time's up".
private struct FeedbackBanner: View {
    let phase: LiveQuestionViewModel.Phase
    let correctAnswer: String
    
    var body: some View {
        switch phase {
        case .answering:
            EmptyView()
        case .correct:
            banner(title: "Correct Answer!", message: "Keep it up",
                   fill: Color.brandGreen, text: .white)
        case .wrong:
            banner(title: "Wrong Answer", message: "Better luck on the next question",
                   fill: Color.appError, text: .white)
        case .timeUp:
            banner(title: "Time's up", message: "The correct answer was \(correctAnswer).",
                   fill: Color.appError.opacity(0.15), text: Color.appError)
        }
    }
    
    
    private func banner(title: String, message: String, fill: Color, text: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.appHeadline)
            
            Text(message)
                .font(.appFootnote)
        }
        .foregroundStyle(text)
        .padding(AppSpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.field)
                .fill(fill)
        )
        .accessibilityElement(children: .combine)
    }
}
