
import Foundation
import Observation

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

    enum LoadState {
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

    private let service: any PlayerChallengeService

    private var challengeTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?
    private var hasSubmittedCurrentQuestion = false

    private var submittedQuestionIndex: Int?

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

    var timerText: String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var isAnswered: Bool {
        phase == .submitted || phase == .revealed
    }

    var revealedAnswerIndex: Int? {
        currentChallenge.revealedAnswerIndex
    }

    var isFinished: Bool {
        currentChallenge.status == .completed ||
        currentChallenge.status == .removed
    }

    var standings: [PlayerResult] {
        currentChallenge.leaderboard
    }

    var standingsTitle: String {
        "Final standings"
    }

    // MARK: - Load

    func load() async {
        loadState = .loading
        startListening()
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

                self?.loadState = .failed
                self?.errorMessage = "Couldn't connect to the challenge."
            }
        }
    }

    // MARK: - Receive Host Updates

    private func receive(_ updated: Challenge) async {
        let previousQuestionIndex = currentChallenge.currentQuestionIndex

        currentChallenge = updated
        loadState = .ready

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
            return
        }

        guard updated.status == .live else {
            phase = .waiting
            stopTimer()
            return
        }

        if updated.currentQuestionIndex != previousQuestionIndex {
            selected = nil
            hasSubmittedCurrentQuestion = false
            submittedQuestionIndex = nil
            submitFailed = false
            seconds = 0
        }

        if updated.answersOpen {
            if !hasSubmittedCurrentQuestion {
                phase = .answering
            }

            startTimer()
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

    // MARK: - Timer

    private func startTimer() {
        guard timerTask == nil else { return }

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

        guard let limit = currentChallenge.secondsPerQuestion else {
            seconds += 1
            return
        }

        guard let startedAt = currentChallenge.questionStartedAt else {
            seconds = limit
            return
        }

        let elapsed = Int(Date().timeIntervalSince(startedAt))
        let remaining = max(limit - elapsed, 0)

        seconds = remaining

        if remaining == 0 && !hasSubmittedCurrentQuestion {
            await submitAnswer(nil)
        }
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
              currentChallenge.answersOpen else {
            return
        }

        isSubmitting = true
        submitFailed = false

        let questionIndex = currentChallenge.currentQuestionIndex

        do {
            try await service.submitAnswer(
                selectedIndex: option,
                for: currentChallenge
            )

            hasSubmittedCurrentQuestion = true
            submittedQuestionIndex = questionIndex
            selected = option
            phase = .submitted
            stopTimer()

        } catch {
            submitFailed = true
            errorMessage = "Couldn't submit your answer. Please try again."
        }

        isSubmitting = false
    }

    // MARK: - Retry

    func retrySubmit() {
        guard submitFailed else { return }

        Task {
            await submitAnswer(selected)
        }
    }

    // MARK: - Final Result

    private func createFinalResult() {
        guard let result = currentChallenge.results?[service.playerID] else {
            return
        }

        finalResult = ChallengeResult(
            correct: result.correctCount,
            total: currentChallenge.questionCount,
            seconds: result.totalSeconds,
            points: result.score,
            xp: result.xpEarned
        )
    }

    // MARK: - Stop

    func stop() {
        challengeTask?.cancel()
        challengeTask = nil
        stopTimer()
    }
}
