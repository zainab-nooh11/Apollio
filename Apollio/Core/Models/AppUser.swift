//
//  AppUser.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation

/// Account type. Stored as a string so it matches the Firestore `role` field
/// the admin feature already checks (users/{uid}.role == "admin").
enum UserRole: String, Codable, Sendable {
    case player
    case admin
}

/// The signed-in user, shared by every feature.
/// Field names match the planned Firestore document users/{uid}.
/// Profile and progress fields (username, photo, level, XP, streak) are added
/// with Feature 10 and the Home screen, once the team agrees on the schema.
struct AppUser: Identifiable, Equatable, Codable, Sendable {
    let id: String
    var fullName: String
    var email: String
    var role: UserRole = .player
}
