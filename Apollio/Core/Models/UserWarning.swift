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
    var id: String
    var message: String
    var adminId: String
    var isRead = false
    var createdAt: Date?
}
