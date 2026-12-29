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
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @Environment(HostNavigator.self) private var navigator

    init(challenge: Challenge, service: any ChallengeService, quizService: any QuizService) {
        _viewModel = State(initialValue: HostLiveViewModel(challenge: challenge, service: service, quizService: quizService))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                switch viewModel.loadState {
                case .loading:
                    ProgressView(L("Loading questions…"))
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
        .scrollPosition($scrollPosition)
        // Next Question can be tapped from far down the standings: start each question at the top.
        .onChange(of: viewModel.questionIndex) { scrollPosition.scrollTo(edge: .top) }
        // A bar, so it's always in reach below the standings without covering them.
        .safeAreaBar(edge: .bottom) {
            if viewModel.loadState == .ready, viewModel.isRevealed { nextBar }
        }
        .appScreenBackground()
        .appNavigationBar(L("Live Challenge"))
        // The game keeps running without the host's screen, so leaving is done with End Challenge.
        .navigationBarBackButtonHidden(true)
        .task { await viewModel.run() }
        .onChange(of: viewModel.finishedChallenge) { _, finished in
            if let finished { navigator.replaceTop(with: .results(finished)) }
        }
        .confirmationDialog(L("End this challenge?"), isPresented: $viewModel.confirmsEnd, titleVisibility: .visible) {
            Button(L("End Challenge"), role: .destructive) { Task { await viewModel.end() } }
        } message: {
            Text(L(viewModel.endSummary))
        }
        .confirmationDialog(L("Close this question?"), isPresented: $viewModel.confirmsClose, titleVisibility: .visible) {
            Button(L("Close Question"), role: .destructive) { Task { await viewModel.closeNow() } }
        } message: {
            Text(L(viewModel.closeSummary))
        }
    }

    // MARK: Game

    @ViewBuilder
    private var game: some View {
        header

        if let message = viewModel.errorMessage {
            VStack(spacing: AppSpacing.small) {
                ErrorBanner(message: message)
                SecondaryButton(title: L("Try Again")) { viewModel.retry() }
            }
            .transition(.opacity)
        }

        if let question = viewModel.currentQuestion, viewModel.phase != .notStarted {
            questionSection(question)
        } else {
            ProgressView(L("Starting the first question…"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.large)
        }

        controls

        if viewModel.isRevealed {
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
                Text(L(viewModel.progressText))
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
                    Text(L("No time limit"))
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
                        pickCount: viewModel.isRevealed ? viewModel.pickCount(for: index) : nil
                    )
                }
            }

            VStack(spacing: 2) {
                Text(L(viewModel.answeredText))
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

    /// What the host can do while a question is open or being scored. Next Question is in `nextBar`.
    @ViewBuilder
    private var controls: some View {
        switch viewModel.phase {
        case .answering:
            if viewModel.canCloseManually {
                SecondaryButton(title: L("Close Question"), isEnabled: !viewModel.isWorking) {
                    Task { await viewModel.requestClose() }
                }
            }
        case .closed:
            if viewModel.errorMessage == nil {
                ProgressView(L("Scoring answers…"))
                    .frame(maxWidth: .infinity)
            }
        case .revealed, .notStarted, .finished:
            EmptyView()
        }
    }

    /// "Next Question" or "Finish Challenge", when the host is ready.
    private var nextBar: some View {
        PrimaryButton(title: viewModel.nextButtonTitle,
                      isLoading: viewModel.isWorking || viewModel.phase == .finished) {
            Task { await viewModel.next() }
        }
        .padding(.horizontal, AppSpacing.large)
        .padding(.vertical, AppSpacing.small)
        .readableContentWidth()
    }

    /// The leaderboard after each question: rank, name, points from this question and total.
    private var standingsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: viewModel.standingsTitle)
            StandingsList(standings: viewModel.standings)
        }
        .transition(.opacity)
    }

    /// Figma: red "End challenge" button.
    private var endButton: some View {
        Button(role: .destructive) {
            viewModel.confirmsEnd = true
        } label: {
            ZStack {
                Text(L("End Challenge")).opacity(viewModel.isEnding ? 0 : 1)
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
            if viewModel.challenge.status == .live, !viewModel.isDeleted {
                SecondaryButton(title: L("Try Again")) { viewModel.retry() }
                endButton
            }
            SecondaryButton(title: L("Back to My Challenges")) { navigator.returnToMyChallenges() }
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
                .foregroundStyle(isCorrect ? Color.appOnAccent : Color.appTextPrimary)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 8).fill(isCorrect ? Color.brandGreen : Color.appFieldFill))
            Text(L(text))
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
