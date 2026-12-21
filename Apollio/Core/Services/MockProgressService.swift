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
}
