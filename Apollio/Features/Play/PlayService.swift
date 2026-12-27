import Foundation

/// What the Play tab needs from outside.
/// The views never know where the data comes from: Create Quiz or the backend
/// provides a type that conforms to this protocol and replaces PreviewPlayService.
protocol PlayService: Sendable {
    // MARK: Sprint 1

    /// Joins a private challenge by its code. Throws a JoinError when it fails.
    func join(code: String) async throws -> Challenge

    /// Public challenges shown in the Discover tab.
    func challenges() async throws -> [Challenge]

    /// Category names for the filter chips ("All" is added by the view model, it is a filter, not data).
    func categories() async throws -> [String]

    // MARK: Sprint 2

    /// The questions of a challenge, created by the quiz creator.
    func questions(for challenge: Challenge) async throws -> [QuizQuestion]

    /// Live list of players in the waiting room. Emits a new array whenever something changes.
    func participants(for challenge: Challenge) -> AsyncStream<[Participant]>

    /// Marks the current user as ready.
    func setReady(in challenge: Challenge) async throws

    /// Returns when the host starts the challenge.
    func challengeStarted(_ challenge: Challenge) async

    /// Sends all answers. The server calculates points and XP and returns the result.
    func submit(answers: [SubmittedAnswer], for challenge: Challenge) async throws -> ChallengeResult

    // MARK: Standings (shared `Challenge` fields, saved by the host)

    /// The current user's ID in `standings` and `results` (their UID), to highlight their row.
    var playerID: String { get }

    /// The challenge with the standings after the question just answered (`rankedStandings`).
    /// `answers` (so far) are only for sample data: the real standings come from the host.
    func challenge(_ challenge: Challenge, afterAnswers answers: [SubmittedAnswer]) async throws -> Challenge

    /// The finished challenge with its final results (`leaderboard`).
    func completedChallenge(_ challenge: Challenge) async throws -> Challenge

    /// Final leaderboard of the challenge (the current user is marked with isMe).
    func leaderboard(for challenge: Challenge) async throws -> [LeaderboardEntry]
}
