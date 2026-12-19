import Foundation
import Observation

/// Logic of the live question screen: loading questions, timer, answering and submitting.
/// It does not calculate points. The server does that when the answers are submitted.
@Observable
@MainActor
final class LiveQuestionViewModel {
    /// What the current question is showing.
    enum Phase: Equatable { case answering, correct, wrong, timeUp }
    enum LoadState { case loading, ready, failed }

    let challenge: Challenge

    private(set) var loadState: LoadState = .loading
    private(set) var questions: [QuizQuestion] = []
    private(set) var index = 0
    private(set) var selected: Int?
    /// With a time limit: seconds left (counts down).
    /// Without a time limit: seconds elapsed (counts up).
    private(set) var seconds: Int
    private(set) var phase: Phase = .answering
    private(set) var isSubmitting = false
    private(set) var submitFailed = false
    /// The standings after the current question, from the shared challenge. nil until they load.
    private(set) var standings: [PlayerStanding]?
    private(set) var standingsFailed = false

    private let service: any PlayService
    private var answers: [SubmittedAnswer] = []
    private var timerTask: Task<Void, Never>?

    /// nil means the creator chose "None" (no time limit).
    private var limit: Int? { challenge.secondsPerQuestion }

    init(challenge: Challenge, service: any PlayService) {
        self.challenge = challenge
        self.service = service
        self.seconds = challenge.secondsPerQuestion ?? 0
    }

    // MARK: Derived state for the view

    var question: QuizQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var total: Int { questions.count }
    var progress: Double { questions.isEmpty ? 0 : Double(index + 1) / Double(questions.count) }
    var isAnswered: Bool { phase != .answering }
    var timerText: String { String(format: "%02d:%02d", seconds / 60, seconds % 60) }

    /// The current user's row in the standings.
    var playerID: String { service.playerID }
    /// "Standings after question 3" (same wording as the host's screen)
    var standingsTitle: String { "Standings after question \(index + 1)" }

    // MARK: Standings

    /// Gets the standings once the current question is answered or its time is up.
    func loadStandings() async {
        guard isAnswered, standings == nil else { return }
        standingsFailed = false
        let question = index
        do {
            let updated = try await service.challenge(challenge, afterAnswers: answers)
            // The player may have moved on while they loaded.
            guard index == question, isAnswered else { return }
            standings = updated.rankedStandings
        } catch is CancellationError {
            // The view went away while loading.
        } catch {
            if index == question { standingsFailed = true }
        }
    }

    // MARK: Loading

    func load() async {
        // Already loaded (the view appeared again): just make sure the timer is running.
        guard questions.isEmpty else {
            startTimer()
            return
        }

        loadState = .loading
        do {
            questions = try await service.questions(for: challenge)
            loadState = questions.isEmpty ? .failed : .ready
            if loadState == .ready { startTimer() }
        } catch is CancellationError {
            // The view went away while loading.
        } catch {
            loadState = .failed
        }
    }

    // MARK: Timer

    private func startTimer() {
        guard timerTask == nil else { return }
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                self?.tick()
            }
        }
    }

    func stop() {
        timerTask?.cancel()
        timerTask = nil
    }

    /// Runs every second. Does nothing once the question was answered or time is up.
    private func tick() {
        guard phase == .answering else { return }

        guard let limit else {
            seconds += 1            // No time limit: just count up.
            return
        }

        seconds -= 1
        if seconds <= 0 {
            seconds = 0
            phase = .timeUp
            record(selected: nil, seconds: limit)
        }
    }

    // MARK: Actions

    /// The player taps an option.
    func select(_ option: Int) {
        guard phase == .answering, let question else { return }
        selected = option
        let taken = limit.map { $0 - seconds } ?? seconds
        record(selected: option, seconds: taken)
        phase = (option == question.correctIndex) ? .correct : .wrong
    }

    /// "Continue" button. Moves to the next question, or submits everything after the last one.
    /// Returns the server result after the last question, otherwise nil.
    func advance() async -> ChallengeResult? {
        if index + 1 < questions.count {
            index += 1
            selected = nil
            seconds = limit ?? 0
            phase = .answering
            standings = nil
            standingsFailed = false
            return nil
        }

        // Last question: stop the timer and send the answers to the server.
        stop()
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            submitFailed = false
            return try await service.submit(answers: answers, for: challenge)
        } catch {
            submitFailed = true     // The player can press Continue again to retry.
            return nil
        }
    }

    // MARK: Private

    /// Stores the answer of the current question (nil selection = time ran out).
    private func record(selected: Int?, seconds: Int) {
        guard let question else { return }
        answers.append(SubmittedAnswer(questionID: question.id,
                                       selectedIndex: selected,
                                       secondsTaken: seconds))
    }
}
