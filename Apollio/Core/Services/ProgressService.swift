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
    /// The player's finished and won challenges in Bahrain-focused categories (Bahrain badges).
    func bahrainProgress(for user: AppUser) async throws -> BahrainProgress

    // Global Rankings
    /// Copies the player's saved name and XP to the public rankings, if they changed.
    /// Players without XP aren't listed.
    func publishRanking(userId: String) async throws
    /// The players with the most XP, highest first.
    func topPlayers(limit: Int) async throws -> [PlayerRanking]
    /// How many ranked players have more XP than this.
    func playerCount(withMoreXPThan xp: Int) async throws -> Int
    /// Admins only: takes suspended and removed players off the rankings and puts reactivated ones
    /// back, until the task is cancelled.
    func syncRankingsWithAccountStatus() async
}
