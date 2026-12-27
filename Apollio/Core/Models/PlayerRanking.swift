//
//  PlayerRanking.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/12/2026.
//

import Foundation

/// One player in the global Rankings (Feature 10). Stored in Firestore as rankings/{uid}: a public
/// copy of the name and XP, because profiles are private (they contain the email).
struct PlayerRanking: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var name: String
    var xp: Int

    var level: Int { PlayerProgress.level(forXP: xp) }
}

/// A player with their position.
struct RankedPlayer: Identifiable, Hashable, Sendable {
    let player: PlayerRanking
    let rank: Int
    var id: String { player.id }

    /// Most XP first. Equal XP shares a rank and the next one is skipped (1, 2, 2, 4), as in challenges.
    static func ranked(_ players: [PlayerRanking]) -> [RankedPlayer] {
        let sorted = players.sorted {
            $0.xp != $1.xp ? $0.xp > $1.xp : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        var ranked: [RankedPlayer] = []
        for (index, player) in sorted.enumerated() {
            let tied = ranked.last.flatMap { $0.player.xp == player.xp ? $0.rank : nil }
            ranked.append(RankedPlayer(player: player, rank: tied ?? index + 1))
        }
        return ranked
    }
}

extension PlayerRanking {
    /// Sample players. The demo player's XP matches MockAuthService.
    static let samples: [PlayerRanking] = [
        .init(id: "r1", name: "Lina M.", xp: 620), .init(id: "r2", name: "Noor H.", xp: 480),
        .init(id: "r3", name: "Sami A.", xp: 480), .init(id: "r4", name: "Maryam K.", xp: 210),
        .init(id: "player-001", name: "Alex Kareem", xp: 145), .init(id: "r5", name: "Yusuf D.", xp: 60)
    ]
}
