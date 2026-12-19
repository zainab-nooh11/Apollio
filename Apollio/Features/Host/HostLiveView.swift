//
//  HostLiveView.swift
//  Apollio
//
//  Created by Zainab Nooh on 14/12/2026.
//

import SwiftUI

/// Live Challenge, host view (Figma: LiveChallenge-HostView, EndChallengeConfirmation;
/// Design Document p.33–34). Shows the question with the correct answer highlighted for the host,
/// the countdown and how many players answered. After each question it reveals the answer and
/// the standings, and the host moves on. The host doesn't answer.
struct HostLiveView: View {
    @State private var viewModel: HostLiveViewModel
    @Environment(HostNavigator.self) private var navigator

    init(challenge: Challenge, service: any ChallengeService, quizService: any QuizService) {
        _viewModel = State(initialValue: HostLiveViewModel(challenge: challenge, service: service, quizService: quizService))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                switch viewModel.loadState {
                case .loading:
                    ProgressView("Loading questions…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, AppSpacing.extraLarge)
                case .failed(let message):
                    failedState(message)
                case .ready:
                    game
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.snappy, value: viewModel.phase)
            .animation(.easeOut(duration: 0.2), value: viewModel.errorMessage)
        }
        .appScreenBackground()
        .appNavigationBar("Live Challenge")
        // The game keeps running without the host's screen, so leaving is done with End Challenge.
        .navigationBarBackButtonHidden(true)
        .task { await viewModel.run() }
        .onChange(of: viewModel.finishedChallenge) { _, finished in
            if let finished { navigator.replaceTop(with: .results(finished)) }
        }
        .confirmationDialog("End this challenge?", isPresented: $viewModel.confirmsEnd, titleVisibility: .visible) {
            Button("End Challenge", role: .destructive) { Task { await viewModel.end() } }
        } message: {
            Text(viewModel.endSummary)
        }
        .confirmationDialog("Close this question?", isPresented: $viewModel.confirmsClose, titleVisibility: .visible) {
            Button("Close Question", role: .destructive) { Task { await viewModel.closeNow() } }
        } message: {
            Text(viewModel.closeSummary)
        }
    }

    // MARK: Game

    @ViewBuilder
    private var game: some View {
        header

        if let message = viewModel.errorMessage {
            VStack(spacing: AppSpacing.small) {
                ErrorBanner(message: message)
                SecondaryButton(title: "Try Again") { viewModel.retry() }
            }
            .transition(.opacity)
        }

        if let question = viewModel.currentQuestion, viewModel.phase != .notStarted {
            questionSection(question)
        } else {
            ProgressView("Starting the first question…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.large)
        }

        controls

        if viewModel.phase == .revealed {
            standingsSection
        }

        if !viewModel.isReadyToFinish {
            endButton
        }
    }

    /// Figma: "QUESTION 3 OF 10", the timer, and the progress bar.
    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(viewModel.challenge.name)
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline) {
                Text(viewModel.progressText)
                    .font(.appCaption)
                    .foregroundStyle(Color.brandBlueText)
                Spacer(minLength: AppSpacing.small)
                if let timer = viewModel.timerText {
                    Label(timer, systemImage: "timer")
                        .font(.appSubheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(viewModel.isTimeRunningOut ? Color.appError : Color.appTextPrimary)
                        .contentTransition(.numericText(countsDown: true))
                        .accessibilityLabel("\(viewModel.secondsLeft ?? 0) seconds left")
                } else {
                    Text("No time limit")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
            }
            ProgressView(value: viewModel.progress)
                .tint(Color.brandBlue)
                .accessibilityLabel(viewModel.challenge.questionProgressText)
        }
    }

    private func questionSection(_ question: Question) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            VStack(alignment: .leading, spacing: 4) {
                if !viewModel.challenge.categoryName.isEmpty {
                    Text(viewModel.challenge.categoryName.uppercased())
                        .font(.appCaption)
                        .foregroundStyle(Color.brandBlueText)
                }
                Text(question.text)
                    .font(.title2.bold())
                    .foregroundStyle(Color.appTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: AppSpacing.small + 4) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    HostOptionRow(
                        letter: String(UnicodeScalar(UInt8(65 + index))),
                        text: option,
                        isCorrect: index == question.correctIndex,
                        pickCount: viewModel.phase == .revealed ? viewModel.pickCount(for: index) : nil
                    )
                }
            }

            VStack(spacing: 2) {
                Text(viewModel.answeredText)
                    .font(.appSubheadline.monospacedDigit())
                    .foregroundStyle(Color.appTextPrimary)
                    .contentTransition(.numericText())
                if let left = viewModel.leftText {
                    Text(left)
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// The main action for the phase, in the scroll content (CLAUDE.md layout rule).
    @ViewBuilder
    private var controls: some View {
        switch viewModel.phase {
        case .answering:
            if viewModel.canCloseManually {
                SecondaryButton(title: "Close Question", isEnabled: !viewModel.isWorking) {
                    Task { await viewModel.requestClose() }
                }
            }
        case .closed:
            if viewModel.errorMessage == nil {
                ProgressView("Scoring answers…")
                    .frame(maxWidth: .infinity)
            }
        case .revealed:
            PrimaryButton(title: viewModel.nextButtonTitle, isLoading: viewModel.isWorking) {
                Task { await viewModel.next() }
            }
        case .notStarted, .finished:
            EmptyView()
        }
    }

    /// The leaderboard after each question: rank, name, points from this question and total.
    private var standingsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: viewModel.standingsTitle)
            if viewModel.standings.isEmpty {
                AppCard {
                    Text("No players to rank yet.")
                        .font(.appSubheadline)
                        .foregroundStyle(Color.appTextSecondary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                AppCard {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.standings) { standing in
                            StandingRow(standing: standing)
                            if standing.id != viewModel.standings.last?.id {
                                Divider().padding(.leading, 48)
                            }
                        }
                    }
                }
            }
        }
        .transition(.opacity)
    }

    /// Figma: red "End challenge" button.
    private var endButton: some View {
        Button(role: .destructive) {
            viewModel.confirmsEnd = true
        } label: {
            ZStack {
                Text("End Challenge").opacity(viewModel.isEnding ? 0 : 1)
                if viewModel.isEnding { ProgressView() }
            }
            .font(.appHeadline)
            .foregroundStyle(Color.appError)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appErrorBackground))
            .overlay(Capsule().stroke(Color.appError.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isEnding)
        .padding(.top, AppSpacing.small)
    }

    private func failedState(_ message: String) -> some View {
        VStack(spacing: AppSpacing.medium) {
            EmptyStateView(systemImage: "exclamationmark.triangle", title: "Can't continue", message: message)
            if viewModel.challenge.status == .live {
                SecondaryButton(title: "Try Again") { viewModel.retry() }
                endButton
            }
            SecondaryButton(title: "Back to My Challenges") { navigator.returnToMyChallenges() }
        }
        .frame(maxWidth: .infinity)
    }
}

/// One answer option. The correct one is always highlighted for the host (Design Document p.33).
private struct HostOptionRow: View {
    let letter: String
    let text: String
    let isCorrect: Bool
    /// Players who picked it, once the answer is revealed.
    let pickCount: Int?

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Text(letter)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(isCorrect ? Color.white : Color.appTextPrimary)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 8).fill(isCorrect ? Color.brandGreen : Color.appFieldFill))
            Text(text)
                .font(.appBody)
                .foregroundStyle(Color.appTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: AppSpacing.small)
            if let pickCount {
                Text("\(pickCount)")
                    .font(.appSubheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.appTextSecondary)
            }
            if isCorrect {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.brandGreen)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 12)
        .frame(minHeight: 52)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.field)
                .fill(isCorrect ? Color.brandGreen.opacity(0.15) : Color.appSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.field)
                .stroke(isCorrect ? Color.brandGreen : Color.appBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([
            "\(letter), \(text)",
            isCorrect ? "correct answer" : nil,
            pickCount.map { "\($0) player\($0 == 1 ? "" : "s")" }
        ].compactMap { $0 }.joined(separator: ", "))
    }
}

/// One player in the standings after a question.
private struct StandingRow: View {
    let standing: PlayerStanding

    private var outcomeIcon: (name: String, color: Color) {
        switch standing.lastOutcome {
        case .correct:  ("checkmark.circle.fill", .brandGreen)
        case .wrong:    ("xmark.circle.fill", .appError)
        case .noAnswer: ("minus.circle", .appTextSecondary)
        }
    }

    private var outcomeText: String {
        switch standing.lastOutcome {
        case .correct:  "correct"
        case .wrong:    "wrong"
        case .noAnswer: "no answer"
        }
    }

    var body: some View {
        HStack(spacing: AppSpacing.small + 4) {
            Text("\(standing.rank)")
                .font(.appHeadline.monospacedDigit())
                .foregroundStyle(standing.rank <= 3 ? Color.white : Color.appTextPrimary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(standing.rank == 1 ? Color.brandGold : standing.rank <= 3 ? Color.brandBlue : Color.appFieldFill))
            VStack(alignment: .leading, spacing: 2) {
                Text(standing.name)
                    .font(.appHeadline)
                    .foregroundStyle(standing.hasLeft ? Color.appTextSecondary : Color.appTextPrimary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: outcomeIcon.name)
                        .foregroundStyle(outcomeIcon.color)
                    Text(standing.hasLeft ? "Left · \(outcomeText)" : outcomeText.capitalized)
                        .foregroundStyle(Color.appTextSecondary)
                }
                .font(.appFootnote)
            }
            Spacer(minLength: AppSpacing.small)
            VStack(alignment: .trailing, spacing: 2) {
                Text(standing.score.formatted())
                    .font(.appHeadline.monospacedDigit())
                    .foregroundStyle(Color.brandBlueText)
                if standing.lastPoints > 0 {
                    Text("+\(standing.lastPoints.formatted())")
                        .font(.appFootnote.monospacedDigit())
                        .foregroundStyle(Color.brandGreen)
                }
            }
        }
        .padding(.vertical, AppSpacing.small + 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(standing.rank), \(standing.name), \(standing.score) points, last question \(outcomeText), plus \(standing.lastPoints)\(standing.hasLeft ? ", left the challenge" : "")")
    }
}

#Preview("Light") {
    NavigationStack {
        HostLiveView(challenge: Challenge.samples[0], service: MockChallengeService(), quizService: MockQuizService())
    }
    .environment(HostNavigator())
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack {
        HostLiveView(challenge: Challenge.samples[0], service: MockChallengeService(), quizService: MockQuizService())
    }
    .environment(HostNavigator())
    .preferredColorScheme(.dark)
}
