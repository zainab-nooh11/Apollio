import Foundation
import Observation

/// Logic of the live question screen. The host controls the game (questions,
/// reveal, scoring); this only follows the challenge document and sends answers.
@Observable
@MainActor
final class LiveQuestionViewModel {

    enum Phase: Equatable {
        case waiting
        case answering
        case submitted
        case revealed
        case finished
    }

    enum LoadState: Equatable {
        case loading
        case ready
        case failed
    }

    let challenge: Challenge

    private(set) var currentChallenge: Challenge
    private(set) var loadState: LoadState = .loading
    private(set) var phase: Phase = .waiting
    private(set) var selected: Int?
    private(set) var seconds = 0
    private(set) var isSubmitting = false
    private(set) var submitFailed = false
    private(set) var errorMessage: String?
    private(set) var finalResult: ChallengeResult?
    private(set) var shouldReturnToPlay = false

    private let service: any PlayerChallengeService

    private var challengeTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var loadTimeoutTask: Task<Void, Never>?

    private var hasSubmittedCurrentQuestion = false
    private var submittedQuestionIndex: Int?
    private var checkedAnswerQuestionIndex: Int?

    /// Offline, Firestore doesn't throw, it just waits. After this many seconds
    /// without the first update we show "Couldn't load the questions".
    private static let loadTimeoutSeconds = 10

    init(
        challenge: Challenge,
        service: any PlayerChallengeService
    ) {
        self.challenge = challenge
        self.currentChallenge = challenge
        self.service = service
    }

    var playerID: String {
        service.playerID
    }

    // MARK: - Question Data

    var question: LiveQuestion? {
        currentChallenge.currentQuestion
    }

    var index: Int {
        max(currentChallenge.currentQuestionIndex, 0)
    }

    var total: Int {
        currentChallenge.questionCount
    }

    var progress: Double {
        guard total > 0 else { return 0 }
        return Double(index + 1) / Double(total)
    }

    var hasTimeLimit: Bool {
        currentChallenge.secondsPerQuestion != nil
    }

    var timerText: String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var isTimeWarning: Bool {
        (phase == .answering || phase == .submitted) &&
        hasTimeLimit && seconds > 0 && seconds <= 5
    }

    var didTimeOut: Bool {
        phase == .submitted && selected == nil && hasSubmittedCurrentQuestion
    }

    /// How the host scored this player's answer, saved together with the revealed answer.
    /// Not worked out from `selected`: a tapped answer may not have been accepted.
    private var scoredOutcome: PlayerStanding.Outcome? {
        guard isRevealed else { return nil }
        return currentChallenge.standings?[playerID]?.lastOutcome
    }

    /// nil when no answer was counted.
    var selectedAnswerIsCorrect: Bool? {
        switch scoredOutcome {
        case .correct: true
        case .wrong: false
        case .noAnswer, nil: nil
        }
    }

    /// The player chose an answer, but it wasn't accepted (for example, it was sent too late).
    var answerWasRejected: Bool {
        isRevealed && selected != nil && selectedAnswerIsCorrect == nil
    }

    /// The result is ready and the player's XP is being added, before the result screen opens.
    var isSavingResult: Bool {
        phase == .finished && finalResult != nil
    }

    /// The answer and standings are showing. They stay on screen after the host finishes, until
    /// the result screen opens; otherwise the last question would flash up again without them.
    var isRevealed: Bool {
        phase == .revealed || (phase == .finished && revealedAnswerIndex != nil)
    }

    var revealedAnswerIndex: Int? {
        currentChallenge.revealedAnswerIndex
    }

    /// Standings after the question just scored (the host updates them, then reveals the answer).
    var standings: [PlayerStanding] {
        currentChallenge.rankedStandings
    }

    var standingsTitle: String {
        L("Standings after question \(index + 1)")
    }

    var isFinished: Bool {
        currentChallenge.status == .completed ||
        currentChallenge.status == .removed
    }

    // MARK: - Load

    func load() async {
        // Already listening (for example the view appeared again): nothing to do.
        guard challengeTask == nil else { return }

        loadState = .loading
        startListening()
        startLoadTimeout()
    }

    /// "Try again" on the failed screen.
    func retry() async {
        stop()
        errorMessage = nil
        await load()
    }

    private func startListening() {
        guard challengeTask == nil else { return }

        challengeTask = Task { [weak self, service, challenge] in
            do {
                for try await updated in service.challengeUpdates(
                    for: challenge.id
                ) {
                    guard !Task.isCancelled else { return }
                    await self?.receive(updated)
                }
            } catch {
                guard !Task.isCancelled else { return }

                guard let self else { return }

                if self.isNotFound(error) {
                    self.errorMessage = "The host deleted this challenge."
                    self.shouldReturnToPlay = true
                    self.stop()
                } else {
                    self.loadTimeoutTask?.cancel()
                    self.loadState = .failed
                    self.errorMessage = "Couldn't connect to the challenge."
                }
            }
        }
    }

    private func startLoadTimeout() {
        loadTimeoutTask?.cancel()

        loadTimeoutTask = Task { [weak self] in
            try? await Task.sleep(
                for: .seconds(LiveQuestionViewModel.loadTimeoutSeconds)
            )

            guard !Task.isCancelled, let self else { return }

            if self.loadState == .loading {
                self.loadState = .failed
            }
        }
    }

    // MARK: - Receive Host Updates

    private func receive(_ updated: Challenge) async {

        let previousQuestionIndex = currentChallenge.currentQuestionIndex

        currentChallenge = updated

        // Data arrived (maybe after a slow start): leave the failed screen.
        if loadState == .failed {
            errorMessage = nil
        }
        loadState = .ready
        loadTimeoutTask?.cancel()

        if updated.status == .completed {
            phase = .finished
            stopTimer()
            createFinalResult()
            return
        }

        if updated.status == .removed {
            phase = .finished
            stopTimer()
            errorMessage = "This challenge has been removed."
            shouldReturnToPlay = true
            return
        }

        guard updated.status == .live else {
            phase = .waiting
            stopTimer()
            return
        }

        if updated.currentQuestionIndex != previousQuestionIndex {
            // Leave the last question's feedback and errors behind before loading the saved answer.
            phase = .waiting
            errorMessage = nil
            selected = nil
            hasSubmittedCurrentQuestion = false
            submittedQuestionIndex = nil
            checkedAnswerQuestionIndex = nil
            submitFailed = false
            seconds = remainingSeconds
        }

        await restoreSavedAnswer()

        if updated.answersOpen {
            if hasSubmittedCurrentQuestion {
                // The player cannot change the submitted answer, but the shared
                // question timer continues until the host closes answering.
                phase = .submitted
                seconds = remainingSeconds
                startTimer()
            } else {
                seconds = remainingSeconds
                phase = .answering
                startTimer()
            }
        } else {
            stopTimer()

            if updated.revealedAnswerIndex != nil {
                phase = .revealed
            } else if hasSubmittedCurrentQuestion {
                phase = .submitted
            } else {
                phase = .waiting
            }
        }
    }

    // MARK: - Restore Saved Answer

    private func restoreSavedAnswer() async {

        let questionIndex = currentChallenge.currentQuestionIndex

        guard questionIndex >= 0,
              checkedAnswerQuestionIndex != questionIndex else {
            return
        }

        do {
            let savedAnswer = try await service.answer(
                for: currentChallenge.id,
                questionIndex: questionIndex
            )

            checkedAnswerQuestionIndex = questionIndex

            guard currentChallenge.currentQuestionIndex == questionIndex else {
                return
            }

            if let savedAnswer {
                selected = savedAnswer.selectedIndex
                hasSubmittedCurrentQuestion = true
                submittedQuestionIndex = questionIndex
            }

        } catch {
            if isNotFound(error) {
                errorMessage = "The host deleted this challenge."
                shouldReturnToPlay = true
                stop()
            } else {
                errorMessage = L("Couldn't restore your saved answer.")
            }
        }
    }

    // MARK: - Timer

    private func startTimer() {
        guard currentChallenge.secondsPerQuestion != nil,
              timerTask == nil else {
            return
        }

        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))

                guard !Task.isCancelled else { return }

                await self?.updateTimer()
            }
        }
    }

    private func updateTimer() async {

        guard currentChallenge.status == .live,
              currentChallenge.answersOpen else {
            stopTimer()
            return
        }

        guard currentChallenge.secondsPerQuestion != nil else {
            stopTimer()
            return
        }

        seconds = remainingSeconds

        if seconds == 0 && !hasSubmittedCurrentQuestion {
            await submitAnswer(nil)
        }
    }

    /// Seconds left for the current question, from the server start time. 0 without a time limit.
    private var remainingSeconds: Int {
        guard let limit = currentChallenge.secondsPerQuestion else { return 0 }
        guard let startedAt = currentChallenge.questionStartedAt else { return limit }
        let elapsed = Int(Date().timeIntervalSince(startedAt))
        return min(max(limit - elapsed, 0), limit)
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    // MARK: - Select Answer

    func select(_ option: Int) {

        guard phase == .answering,
              currentChallenge.answersOpen,
              let question,
              question.options.indices.contains(option),
              !hasSubmittedCurrentQuestion,
              !isSubmitting else {
            return
        }

        selected = option

        Task {
            await submitAnswer(option)
        }
    }

    // MARK: - Submit Answer

    private func submitAnswer(_ option: Int?) async {

        guard !hasSubmittedCurrentQuestion,
              !isSubmitting,
              currentChallenge.status == .live,
              currentChallenge.answersOpen else {
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }
        submitFailed = false

        let questionIndex = currentChallenge.currentQuestionIndex

        do {
            try await service.submitAnswer(
                selectedIndex: option,
                for: currentChallenge
            )

            // The reply can arrive after the host has moved on: it isn't about the new question.
            guard currentChallenge.currentQuestionIndex == questionIndex else { return }

            errorMessage = nil
            hasSubmittedCurrentQuestion = true
            submittedQuestionIndex = questionIndex
            checkedAnswerQuestionIndex = questionIndex
            selected = option
            // The host may already have revealed the answer or finished: don't go back.
            if phase == .answering || phase == .waiting { phase = .submitted }
            // Keep the timer running. The host's answersOpen update is what stops it.

        } catch {
            guard currentChallenge.currentQuestionIndex == questionIndex else { return }
            submitFailed = true
            errorMessage = L("Couldn't submit your answer. Please try again.")
        }
    }

    // MARK: - Retry

    func retrySubmit() {
        guard submitFailed else { return }

        Task {
            await submitAnswer(selected)
        }
    }

    // MARK: - Leave

    func leave() async {
        do {
            try await service.leave(currentChallenge)
        } catch {
            errorMessage = L("Couldn't update your leave status.")
        }

        stop()
    }

    // MARK: - Final Result

    private func createFinalResult() {

        guard let result = currentChallenge.results?[service.playerID] else {
            errorMessage = L("Your final result isn't available yet.")
            return
        }

        errorMessage = nil

        finalResult = ChallengeResult(
            correct: result.correctCount,
            total: currentChallenge.questionCount,
            seconds: result.totalSeconds,
            points: result.score,
            xp: result.xpEarned
        )
    }

    // MARK: - Error Handling

    private func isNotFound(_ error: Error) -> Bool {
        guard let serviceError = error as? ServiceError else {
            return false
        }

        if case .notFound = serviceError {
            return true
        }

        return false
    }

    // MARK: - Stop

    func stop() {
        challengeTask?.cancel()
        challengeTask = nil

        loadTimeoutTask?.cancel()
        loadTimeoutTask = nil

        stopTimer()
    }
}
