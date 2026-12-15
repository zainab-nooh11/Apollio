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
    /// Saves a new challenge, or a draft's settings, as a draft.
    func saveDraft(_ challenge: Challenge) async throws -> Challenge
    /// Saves the settings and opens the lobby: reserves a unique 6-digit join code
    /// and sets the status to waiting. Works for new challenges and drafts.
    func openLobby(_ challenge: Challenge) async throws -> Challenge
    /// Deletes a challenge nobody has joined (e.g. a draft) and frees its join code.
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
}
