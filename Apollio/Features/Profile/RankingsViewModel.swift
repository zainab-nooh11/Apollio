//
//  RankingsViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/12/2026.
//

import Foundation
import Observation

/// Loads the top 50 players by XP and the signed-in player's own position.
@Observable
final class RankingsViewModel {
    static let limit = 50

    /// Nil until loaded.
    private(set) var players: [RankedPlayer]?
    /// The signed-in player's position when they aren't in the top 50. Nil if listed, or without XP.
    private(set) var myPosition: RankedPlayer?
    private(set) var errorMessage: String?

    func load(user: AppUser?, service: any ProgressService) async {
        guard let user else { return }
        do {
            // Adds the player's latest name and XP first. If that fails, the list can still be shown.
            try? await service.publishRanking(userId: user.id)
            let top = RankedPlayer.ranked(try await service.topPlayers(limit: Self.limit))
            var mine: RankedPlayer?
            if user.xp > 0, !top.contains(where: { $0.id == user.id }) {
                mine = RankedPlayer(player: PlayerRanking(id: user.id, name: user.fullName, xp: user.xp),
                                    rank: try await service.playerCount(withMoreXPThan: user.xp) + 1)
            }
            players = top
            myPosition = mine
            errorMessage = nil
        } catch {
            // Cancelled when the screen closes while loading: nothing to show.
            guard !Task.isCancelled else { return }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? ServiceError.unknown.errorDescription
        }
    }
}
