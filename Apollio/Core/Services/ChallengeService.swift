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
/// Lobby and live-game methods are added in Features 3 and 4.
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
}
