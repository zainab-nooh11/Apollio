//
//  InputValidator.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import Foundation

/// Shared input rules, so every form in the app (sign up, login, forgot password,
/// edit profile, settings) validates the same way.
enum InputValidator {
    /// Minimum password length (Figma: "Use at least 8 characters with a number").
    static let minimumPasswordLength = 8

    /// Removes leading and trailing spaces and new lines.
    static func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Basic email format check: name@domain.tld
    static func isValidEmail(_ value: String) -> Bool {
        let pattern = #/[A-Z0-9a-z._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/#
        return (try? pattern.wholeMatch(in: trimmed(value))) != nil
    }

    /// Standard email field message (Figma wording), or nil when the email is valid.
    static func emailMessage(for value: String) -> String? {
        let email = trimmed(value)
        if email.isEmpty { return L("Email address is required") }
        if !isValidEmail(email) { return L("Enter a valid email address") }
        return nil
    }

    /// Longest full name the security rules accept.
    static let maximumNameLength = 50

    /// Full name message (Figma wording), or nil when the name is valid.
    static func fullNameMessage(for value: String) -> String? {
        let name = trimmed(value)
        if name.isEmpty { return L("Full name is required") }
        if name.count > maximumNameLength { return L("Use \(maximumNameLength) characters or fewer") }
        return nil
    }

    /// The stored form of a typed username: "  @Alex.K " → "alex.k"
    static func normalizedUsername(_ value: String) -> String {
        let name = trimmed(value).lowercased()
        return name.hasPrefix("@") ? String(name.dropFirst()) : name
    }

    /// Username message, or nil when the format is valid (same format as the security rules).
    /// Whether it's free is checked when saving.
    static func usernameMessage(for value: String) -> String? {
        let name = normalizedUsername(value)
        if name.isEmpty { return L("Username is required") }
        let pattern = #/[a-z0-9._]{3,20}/#
        if (try? pattern.wholeMatch(in: name)) == nil {
            return L("Use 3–20 letters, numbers, dots or underscores")
        }
        return nil
    }

    /// At least 8 characters and at least one number.
    static func isStrongPassword(_ value: String) -> Bool {
        value.count >= minimumPasswordLength && value.contains(where: \.isNumber)
    }
}
