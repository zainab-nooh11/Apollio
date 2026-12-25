//
//  ChallengeService.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation

/// Shared access to challenges for the host (Features 2–4).
/// FirestoreChallengeService is the real one; MockChallengeService is for previews.
/// Errors are ServiceError.
/// Live-game methods are added in Feature 4.
protocol ChallengeService: AnyObject {
    /// An ID for a new challenge. Nothing is saved until `saveDraft` or `openLobby`.
    func newChallengeID() -> String
    func challenge(id: String) async throws -> Challenge?
    /// Challenges the user hosts (every status), newest first.
    func challenges(hostedBy hostId: String) async throws -> [Challenge]
    /// How many challenges the user hosts (every status), without loading them (Profile).
    func challengeCount(hostedBy hostId: String) async throws -> Int
    /// Updates the host's name copied into their challenges, after they rename themselves.
    func updateHostName(_ name: String, hostedBy hostId: String) async throws
    /// Saves a new challenge, or a draft's settings, as a draft.
    func saveDraft(_ challenge: Challenge) async throws -> Challenge
    /// Saves the settings and opens the lobby: reserves a unique 6-digit join code
    /// and sets the status to waiting. Works for new challenges and drafts.
    func openLobby(_ challenge: Challenge) async throws -> Challenge
    /// Deletes a draft, waiting or live challenge with its players, answers and join code, all at once.
    /// Everyone following it with `updates(of:)` gets ServiceError.notFound, so they can leave.
    /// Throws `outOfDate` if it's already completed or removed. Does nothing if it's already deleted.
    func delete(_ challenge: Challenge) async throws

    // MARK: Lobby (Feature 3)

    /// The challenge, then again each time it changes (status, player count).
    /// Ends with ServiceError.notFound if it's deleted. Stops listening when the task is cancelled.
    func updates(of challengeId: String) -> AsyncThrowingStream<Challenge, Error>
    /// The joined players, oldest first, then again each time someone joins, leaves or is ready.
    /// Stops listening when the task is cancelled.
    func players(in challengeId: String) -> AsyncThrowingStream<[ChallengePlayer], Error>
    /// Starts the challenge (waiting → live). `readyPlayerIDs` are the players who are ready;
    /// at least `Challenge.minimumReadyPlayersToStart` are needed, and the rules check them.
    func start(_ challenge: Challenge, readyPlayerIDs: [String]) async throws -> Challenge

    // MARK: Live game (Feature 4, host)
    // The host's device is the only writer of the challenge while it's live. Each step checks
    // the stored state in a transaction, so repeating one (a retry, a second tap, the app
    // reopening) never opens, scores or completes something twice.

    /// Opens question `index` for answers: the question without its answer, the server start
    /// time, and answers open. Only the first question, or the one after the last scored question.
    /// `questionCount` is the number of questions in play (the quiz may have changed since setup).
    func openQuestion(_ index: Int, _ question: LiveQuestion, questionCount: Int,
                      in challengeId: String) async throws -> Challenge
    /// Stops accepting answers for question `index`. Does nothing if it's already closed.
    func closeQuestion(_ index: Int, in challengeId: String) async throws -> Challenge
    /// The answers to question `index`, live, for "players answered". Stops when the task is cancelled.
    func answers(in challengeId: String, questionIndex: Int) -> AsyncThrowingStream<[ChallengeAnswer], Error>
    /// The answers to question `index`, read from the server. Used to score once it's closed.
    func finalAnswers(in challengeId: String, questionIndex: Int) async throws -> [ChallengeAnswer]
    /// Reveals the correct answer of the closed question `index` and saves the standings after it.
    /// Saved only if `index` wasn't scored yet; otherwise returns the challenge unchanged.
    func reveal(_ index: Int, correctIndex: Int, standings: [String: PlayerStanding],
                in challengeId: String) async throws -> Challenge
    /// Ends the challenge (live → completed) with the final leaderboard and adds one play to the quiz.
    /// Does nothing if it's already completed.
    func complete(_ challengeId: String, results: [String: PlayerResult]) async throws -> Challenge
}
