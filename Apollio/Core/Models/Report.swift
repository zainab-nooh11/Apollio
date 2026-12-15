//
//  Report.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Something a player or the AI reported for administrators to review (Features 6–7).
/// Firestore: reports/{id}.
struct Report: Identifiable, Hashable, Codable, Sendable {
    enum TargetType: String, Codable, CaseIterable, Sendable {
        case quiz, question, challenge, user
    }

    enum Source: String, Codable, Sendable {
        case player
        /// Created by AI moderation, e.g. a banned word was detected.
        case ai
    }

    enum Status: String, Codable, Sendable {
        case open, resolved
    }

    var id: String
    var targetType: TargetType
    /// The reported quiz, challenge or user. For a question, the question's id.
    var targetId: String
    /// The quiz that contains the reported question (only for questions).
    var quizId: String?
    /// What to show in the list, e.g. the quiz title or question text.
    var targetTitle: String
    var reason: String
    var source: Source = .player
    /// Who sent it (for AI reports, the user whose action triggered the check).
    var reporterId: String
    var status: Status = .open
    /// What the admin did, e.g. "kept", "edited", "removed".
    var resolution: String?
    var resolvedBy: String?
    var createdAt: Date?
    var resolvedAt: Date?
}
