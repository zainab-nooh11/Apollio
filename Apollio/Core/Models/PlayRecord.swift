//
//  PlayRecord.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation

/// One finished challenge in a player's history. Firestore: users/{uid}/plays/{challengeId}.
/// Copied from the challenge's final results when its XP is added; it never changes after that.
struct PlayRecord: Identifiable, Hashable, Codable, Sendable {
    /// The challenge's ID.
    var id: String
    var name: String
    var categoryName: String
    var score: Int
    var correctCount: Int
    var questionCount: Int
    var rank: Int
    var playerCount: Int
    var xpEarned: Int
    var playedAt: Date
}

extension PlayRecord {
    /// Sample history for previews and the mock service (the demo player, 145 XP in total).
    static let samples: [PlayRecord] = [
        PlayRecord(id: "play-3", name: "Bahrain Heritage Night", categoryName: "Bahrain History", score: 5_240,
                   correctCount: 6, questionCount: 10, rank: 1, playerCount: 8, xpEarned: 60, playedAt: .now.addingTimeInterval(-3_600)),
        PlayRecord(id: "play-2", name: "Tech Titans", categoryName: "Tech & Science", score: 4_310,
                   correctCount: 5, questionCount: 10, rank: 2, playerCount: 6, xpEarned: 45, playedAt: .now.addingTimeInterval(-90_000)),
        PlayRecord(id: "play-1", name: "World Cup Quiz", categoryName: "Sports", score: 4_960,
                   correctCount: 6, questionCount: 12, rank: 4, playerCount: 12, xpEarned: 40, playedAt: .now.addingTimeInterval(-176_400))
    ]
}
