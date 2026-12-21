//
//  ProgressService.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation

/// A player's progress: adds finished challenges to their XP, level, streak, wins and history.
/// Implementations: FirestoreProgressService, MockProgressService.
protocol ProgressService: AnyObject {
    /// Adds every finished challenge this player hasn't claimed yet, oldest first, each exactly once.
    /// Returns the updated profile, or nil if there was nothing new.
    func claimResults(for user: AppUser) async throws -> AppUser?
    /// The player's finished challenges, newest first.
    func plays(userId: String, limit: Int) async throws -> [PlayRecord]
}
