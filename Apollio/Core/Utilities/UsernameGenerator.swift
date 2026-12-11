//
//  UsernameGenerator.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Builds usernames from an email address at sign up.
/// Usernames are lowercase letters, numbers, dots and underscores, 3–20 characters.
/// Uniqueness is checked by the auth service (Firestore `usernames` collection).
enum UsernameGenerator {
    static let minimumLength = 3
    static let maximumLength = 20

    private static let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789._")

    /// "Sara.Ali+quiz@gmail.com" → "sara.ali"
    static func base(fromEmail email: String) -> String {
        let localPart = email.lowercased().split(separator: "@").first.map(String.init) ?? ""
        let beforePlus = localPart.split(separator: "+").first.map(String.init) ?? ""
        var name = String(beforePlus.filter { allowed.contains($0) }.prefix(maximumLength))
        if name.count < minimumLength { name = "player" }
        return name
    }

    /// The names to try, in order: the base, then the base with a random number.
    static func candidates(fromEmail email: String, count: Int = 5) -> [String] {
        let base = base(fromEmail: email)
        let numbered = (1..<count).map { _ in
            let suffix = String(Int.random(in: 1000...9999))
            return String(base.prefix(maximumLength - suffix.count)) + suffix
        }
        return [base] + numbered
    }
}
