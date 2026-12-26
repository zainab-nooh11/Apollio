//
//  UserWarning.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// A warning an administrator sent to a user (Feature 6), or a note about a
/// moderation action on their content (Feature 7: "Notify the creator").
/// Firestore: users/{uid}/warnings/{id}.
struct UserWarning: Identifiable, Hashable, Codable, Sendable {
    enum Kind: String, Codable, Sendable {
        /// Sent from User Management (Feature 6).
        case warning
        /// A moderation action on the user's content (Feature 7).
        case moderation
    }

    var id: String
    /// Optional, so warnings saved before these fields still load.
    var kind: Kind?
    /// Short heading, e.g. "Quiz removed". At most 100 characters.
    var title: String?
    var message: String
    var adminId: String
    var isRead = false
    var createdAt: Date?
}
