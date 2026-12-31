//
//  MockProgressService.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation

/// In-memory ProgressService for previews, and for running without GoogleService-Info.plist.
/// Only the demo player has a history, and there's never anything new to claim.
final class MockProgressService: ProgressService {
    func claimResults(for user: AppUser) async throws -> AppUser? { nil }

    func plays(userId: String, limit: Int) async throws -> [PlayRecord] {
        userId == "player-001" ? Array(PlayRecord.samples.prefix(limit)) : []
    }

    func bahrainProgress(for user: AppUser) async throws -> BahrainProgress {
        user.id == "player-001" ? BahrainProgress(finished: 1, won: 1) : BahrainProgress()   // As in PlayRecord.samples.
    }

    func publishRanking(userId: String) async throws {}

    func topPlayers(limit: Int) async throws -> [PlayerRanking] {
        Array(PlayerRanking.samples.sorted { $0.xp > $1.xp }.prefix(limit))
    }

    func playerCount(withMoreXPThan xp: Int) async throws -> Int {
        PlayerRanking.samples.count { $0.xp > xp }
    }

    func syncRankingsWithAccountStatus() async {}
}
