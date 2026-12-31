//
//  HostLiveViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 14/12/2026.
//

import Foundation
import Observation

/// Live Challenge, host view (Feature 4). The host's device runs the game:
///   open question → answers close (time up, everyone answered, or the host) → score →
///   reveal the answer and the standings → the host taps Next → … → Finish or End.
/// Each step is one transaction in ChallengeService, safe to repeat, so the game can resume after
/// the app closes or the screen reopens: it continues from whatever the challenge document says.
/// The host doesn't play. Players follow the same document (Feature 12).
@Observable
final class HostLiveViewModel {
    enum LoadState: Equatable {
        case loading
        case ready
        case failed(String)
    }

    /// Extra time after the countdown before answers close: answers already sent still arrive
    /// (the rules accept them until 2 seconds after the deadline).
    static let closeGrace: TimeInterval = 2

    private(set) var challenge: Challenge
    private(set) var loadState: LoadState = .loading
    private(set) var deck: LiveQuestionDeck?
    private(set) var players: [ChallengePlayer] = []
    /// Answers to the current question (live while it's open).
    private(set) var answers: [ChallengeAnswer] = []
    private(set) var secondsLeft: Int?
    /// A step (open, close, score, end) is being saved.
    private(set) var isWorking = false
    private(set) var isEnding = false
    /// Deleted on another device while this screen is open: nothing left to run or end.
    private(set) var isDeleted = false
    private(set) var errorMessage: String?
    /// Set when the challenge is completed; the view opens the results.
    private(set) var finishedChallenge: Challenge?
    var confirmsEnd = false
    /// "Close Question" was tapped while some players are still answering.
    var confirmsClose = false

    private let service: any ChallengeService
    private let quizService: any QuizService
    private var hasLoadedPlayers = false
    /// After a failed step, automatic steps wait until the host taps Try Again.
    private var isPaused = false
    /// When answers close on this device's clock, for the current question.
    private var deadline: Date?
    private var answersTask: Task<Void, Never>?
    private var answersQuestionIndex: Int?

    init(challenge: Challenge, service: any ChallengeService, quizService: any QuizService) {
        self.challenge = challenge
        self.service = service
        self.quizService = quizService
    }

    // MARK: Display

    var phase: Challenge.LivePhase { challenge.livePhase }
    var questionIndex: Int { challenge.currentQuestionIndex }
    var questionCount: Int { deck?.count ?? challenge.questionCount }

    /// The current question with its correct answer (the host may see it).
    var currentQuestion: Question? {
        guard let deck, deck.questions.indices.contains(questionIndex) else { return nil }
        return deck.questions[questionIndex]
    }

    /// "QUESTION 3 OF 10"
    var progressText: String { L("QUESTION \(max(questionIndex, 0) + 1) OF \(questionCount)") }

    var progress: Double {
        questionCount == 0 ? 0 : Double(max(questionIndex, 0) + 1) / Double(questionCount)
    }

    /// "00:18", or nil without a time limit.
    var timerText: String? {
        guard challenge.secondsPerQuestion != nil else { return nil }
        let seconds = phase == .answering ? (secondsLeft ?? challenge.secondsPerQuestion ?? 0) : 0
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var isTimeRunningOut: Bool { phase == .answering && (secondsLeft ?? .max) <= 5 }

    /// Players still in the game.
    var activePlayers: [ChallengePlayer] { players.filter { !$0.hasLeft } }
    /// Players still in the game who chose an answer. Shown to the host.
    var answeredCount: Int { activeCount(in: answers.filter { $0.selectedIndex != nil }) }
    /// Also counts players whose time ran out: their app saves an answer without an option, so
    /// there's nothing more to wait for. Used only to decide when to close the question.
    private var respondedCount: Int { activeCount(in: answers) }

    private func activeCount(in answers: [ChallengeAnswer]) -> Int {
        Set(answers.map(\.playerId)).intersection(activePlayers.map(\.id)).count
    }

    /// "18 of 24 players answered"
    var answeredText: String {
        let total = activePlayers.count
        return L("\(answeredCount) of \(total) player\(total == 1 ? "" : "s") answered")
    }

    /// Every player still in the game has answered or run out of time. Players who left aren't waited for.
    var everyoneAnswered: Bool { respondedCount >= activePlayers.count }

    /// Shown in the close confirmation: "2 players haven't answered yet."
    var closeSummary: String {
        let waiting = max(activePlayers.count - respondedCount, 0)
        return L("\(waiting) player\(waiting == 1 ? " hasn't" : "s haven't") answered yet. ")
            + L("They won't be able to answer this question.")
    }

    /// "2 players left the challenge", or nil.
    var leftText: String? {
        let left = players.count - activePlayers.count
        return left == 0 ? nil : L("\(left) player\(left == 1 ? "" : "s") left the challenge")
    }

    /// How many players picked each option (shown once the answer is revealed).
    func pickCount(for option: Int) -> Int {
        answers.filter { $0.selectedIndex == option }.count
    }

    var standings: [PlayerStanding] { challenge.rankedStandings }

    /// "Standings after question 3"
    var standingsTitle: String { L("Standings after question \(questionIndex + 1)") }

    var nextButtonTitle: String { challenge.isOnLastQuestion ? "Finish Challenge" : "Next Question" }

    /// The answer and standings are showing. They stay on screen after the challenge completes, until
    /// the results open; otherwise the last question would flash up again without them.
    var isRevealed: Bool {
        phase == .revealed || (phase == .finished && challenge.revealedAnswerIndex != nil)
    }

    /// Only questions without a time limit can be closed by the host. Timed ones close by themselves.
    var canCloseManually: Bool { phase == .answering && challenge.secondsPerQuestion == nil }

    /// The last question's results are showing: Finish Challenge ends the game, so End Challenge is hidden.
    var isReadyToFinish: Bool { isRevealed && challenge.isOnLastQuestion }

    /// Shown in the end confirmation.
    var endSummary: String {
        guard questionIndex >= 0 else { return "Players will be taken directly to results." }
        return L("Players will be taken directly to results. \(challenge.questionProgressText) · \(answeredText).")
    }

    // MARK: Running the game

    /// Runs until the screen closes (the view's task is cancelled): follows the challenge and its
    /// players, and moves the game on when it's time. Listeners stop when it returns.
    func run() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.listenToChallenge() }
            group.addTask { await self.listenToPlayers() }
            group.addTask { await self.drive() }
        }
        stopListeningToAnswers()
    }

    private func listenToChallenge() async {
        do {
            for try await updated in service.updates(of: challenge.id) {
                apply(updated)
            }
        } catch is CancellationError {
        } catch ServiceError.notFound {
            isDeleted = true
            loadState = .failed("This challenge was deleted.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func listenToPlayers() async {
        do {
            for try await list in service.players(in: challenge.id) {
                players = list
                hasLoadedPlayers = true
            }
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Loads the questions, then checks four times a second what should happen next.
    private func drive() async {
        await loadQuestions()
        while !Task.isCancelled {
            await step()
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    /// The quiz with its correct answers, in this challenge's order. Kept only on this device.
    func loadQuestions() async {
        guard deck == nil else { return }
        loadState = .loading
        do {
            guard let quiz = try await quizService.quiz(id: challenge.quizId) else {
                loadState = .failed("The quiz for this challenge was deleted, so it can't continue. You can still end it.")
                return
            }
            guard !isDeleted else { return }
            let deck = LiveQuestionDeck(quiz: quiz, challengeId: challenge.id)
            guard deck.isPlayable else {
                loadState = .failed("This quiz's questions or answers can't be loaded. You can still end the challenge.")
                return
            }
            self.deck = deck
            loadState = .ready
        } catch is CancellationError {
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    /// One look at the game: opens, closes or scores a question when it's time.
    private func step() async {
        guard loadState == .ready, deck != nil, !isWorking, !isPaused, finishedChallenge == nil else { return }
        switch phase {
        case .notStarted:
            if challenge.status == .live { await perform { try await self.openQuestion(0) } }
        case .answering:
            listenToAnswers(for: questionIndex)
            updateCountdown()
            if shouldCloseAnswers { await perform { try await self.closeAnswers() } }
        case .closed:
            // Wait for the player list: scoring needs every player's name.
            if hasLoadedPlayers { await perform { try await self.scoreCurrentQuestion() } }
        case .revealed:
            secondsLeft = 0
        case .finished:
            finishedChallenge = challenge
        }
    }

    private var shouldCloseAnswers: Bool {
        if let deadline, Date.now >= deadline.addingTimeInterval(Self.closeGrace) { return true }
        // Everyone still playing has answered (once the player list has loaded): close at once.
        return hasLoadedPlayers && everyoneAnswered
    }

    private func updateCountdown() {
        if deadline == nil, let seconds = challenge.secondsPerQuestion {
            // Reopened during a question: count from the server start time.
            deadline = (challenge.questionStartedAt ?? .now).addingTimeInterval(TimeInterval(seconds))
        }
        secondsLeft = deadline.map { max(Int($0.timeIntervalSinceNow.rounded(.up)), 0) }
    }

    // MARK: Host actions

    /// "Next Question", or "Finish Challenge" after the last one.
    func next() async {
        guard phase == .revealed, !isWorking else { return }
        if challenge.isOnLastQuestion {
            await end()
        } else {
            await perform { try await self.openQuestion(self.questionIndex + 1) }
        }
    }

    /// "Close Question" (no time limit only): asks first while players are still answering, otherwise closes.
    func requestClose() async {
        guard phase == .answering, !isWorking else { return }
        if hasLoadedPlayers, everyoneAnswered {
            await closeNow()
        } else {
            confirmsClose = true
        }
    }

    /// Ends a question without a time limit.
    func closeNow() async {
        guard phase == .answering, !isWorking else { return }
        await perform { try await self.closeAnswers() }
    }

    /// Ends the challenge: an open question is closed and scored first, so answers already sent
    /// count. Then the final leaderboard is saved and everyone goes to the results.
    func end() async {
        guard !isEnding else { return }
        isEnding = true
        defer { isEnding = false }
        isPaused = false
        // Let a step that's already saving finish first.
        while isWorking { try? await Task.sleep(for: .milliseconds(100)) }
        await perform {
            if self.phase == .answering { try await self.closeAnswers() }
            if self.phase == .closed, self.deck != nil { try await self.scoreCurrentQuestion() }
            try await self.complete()
        }
    }

    /// After an error: lets the automatic steps continue.
    func retry() {
        errorMessage = nil
        isPaused = false
        if case .failed = loadState, deck == nil {
            Task { await loadQuestions() }
        }
    }

    // MARK: Steps

    private func perform(_ action: @escaping () async throws -> Void) async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            try await action()
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
            isPaused = true
        }
    }

    private func openQuestion(_ index: Int) async throws {
        guard let deck, let question = deck.liveQuestion(at: index) else { return }
        let opened = try await service.openQuestion(index, question, questionCount: deck.count, in: challenge.id)
        apply(opened)
        // Count from now: players count from when the question reaches them, about the same moment.
        if opened.currentQuestionIndex == index, opened.answersOpen {
            deadline = opened.secondsPerQuestion.map { Date.now.addingTimeInterval(TimeInterval($0)) }
        }
    }

    private func closeAnswers() async throws {
        apply(try await service.closeQuestion(questionIndex, in: challenge.id))
    }

    /// Scores the closed question from the answers on the server, then reveals it with the new standings.
    private func scoreCurrentQuestion() async throws {
        let index = questionIndex
        guard let correctIndex = deck?.correctIndex(at: index) else { return }
        guard challenge.lastScoredQuestionIndex == index - 1 else { throw ServiceError.outOfDate }
        let finalAnswers = try await service.finalAnswers(in: challenge.id, questionIndex: index)
        let standings = ScoreCalculator.standings(
            afterQuestion: index, correctIndex: correctIndex, answers: finalAnswers, players: players,
            previous: challenge.standings ?? [:], questionStartedAt: challenge.questionStartedAt,
            secondsPerQuestion: challenge.secondsPerQuestion)
        answers = finalAnswers
        apply(try await service.reveal(index, correctIndex: correctIndex, standings: standings, in: challenge.id))
    }

    private func complete() async throws {
        // Everyone who joined gets a row, even if the challenge ended before any question was scored.
        var standings = challenge.standings ?? [:]
        for player in players where standings[player.id] == nil {
            standings[player.id] = .starting(name: player.name, hasLeft: player.hasLeft)
        }
        let completed = try await service.complete(challenge.id, results: ScoreCalculator.results(from: standings))
        apply(completed)
    }

    /// Uses a newer challenge snapshot (from a step or the listener), ignoring older ones.
    private func apply(_ updated: Challenge) {
        guard updated.isAtOrAfter(challenge) else { return }
        let movedToNewQuestion = updated.currentQuestionIndex != challenge.currentQuestionIndex
        challenge = updated
        // The question closed by itself (time up or everyone answered) while the host was deciding.
        if updated.livePhase != .answering { confirmsClose = false }
        if movedToNewQuestion {
            answers = []
            deadline = nil
            secondsLeft = nil
            stopListeningToAnswers()
        }
        switch updated.status {
        case .completed:
            finishedChallenge = updated
        case .removed:
            loadState = .failed("An administrator removed this challenge.")
        default:
            break
        }
    }

    // MARK: Answers listener

    private func listenToAnswers(for index: Int) {
        guard answersQuestionIndex != index else { return }
        stopListeningToAnswers()
        answersQuestionIndex = index
        let stream = service.answers(in: challenge.id, questionIndex: index)
        answersTask = Task { [weak self] in
            do {
                for try await list in stream {
                    guard let self, self.questionIndex == index else { return }
                    self.answers = list
                }
            } catch {
                // Only the count is affected; closing still uses a fresh read from the server.
            }
        }
    }

    private func stopListeningToAnswers() {
        answersTask?.cancel()
        answersTask = nil
        answersQuestionIndex = nil
    }
}
