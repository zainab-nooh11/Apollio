//
//  AppUser.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation

/// Account type. Stored as a string in the Firestore `role` field (users/{uid}.role).
/// Only an administrator can set "admin" (in the Firebase console); the app
/// always creates new accounts as "player".
enum UserRole: String, Codable, Sendable {
    case player
    case admin
}

/// The signed-in user, shared by every feature.
/// Stored in Firestore as users/{uid}: the document ID is the Firebase Auth UID,
/// so `id` itself is not saved as a field. See FIREBASE_SCHEMA.md.
struct AppUser: Identifiable, Equatable, Codable, Sendable {
    /// Account state, set by administrators.
    /// `removed` is a soft delete: the app can't delete another person's
    /// login on the free plan, so the account is blocked instead.
    enum Status: String, Codable, Sendable {
        case active, suspended, removed
    }

    /// Totals shown on the Profile screen (Feature 10).
    struct Stats: Equatable, Codable, Sendable {
        var challengesWon = 0
        var challengesCreated = 0
        var quizzesCreated = 0
    }

    let id: String
    var fullName: String
    /// Unique, lowercase. Generated from the email at sign up, editable in Profile.
    var username: String
    var email: String
    var role: UserRole = .player
    var status: Status = .active
    /// Reserved for guest play (anonymous sign-in), which isn't built yet.
    var isGuest = false
    var xp = 0
    var level = 1
    var streak = 0
    var stats = Stats()
    var reportCount = 0
    /// Set by the server when the account is created.
    var createdAt: Date?

    init(id: String, fullName: String, username: String, email: String, role: UserRole = .player) {
        self.id = id
        self.fullName = fullName
        self.username = username
        self.email = email
        self.role = role
    }

    // MARK: Codable
    // Missing fields fall back to their defaults, so documents created by hand
    // in the Firebase console (e.g. the first admin) still load.

    enum CodingKeys: String, CodingKey {
        case id, fullName, username, email, role, status, isGuest
        case xp, level, streak, stats, reportCount, createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        fullName = try c.decodeIfPresent(String.self, forKey: .fullName) ?? ""
        username = try c.decodeIfPresent(String.self, forKey: .username) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        role = try c.decodeIfPresent(UserRole.self, forKey: .role) ?? .player
        status = try c.decodeIfPresent(Status.self, forKey: .status) ?? .active
        isGuest = try c.decodeIfPresent(Bool.self, forKey: .isGuest) ?? false
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? 1
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        stats = try c.decodeIfPresent(Stats.self, forKey: .stats) ?? Stats()
        reportCount = try c.decodeIfPresent(Int.self, forKey: .reportCount) ?? 0
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt)
    }
}
