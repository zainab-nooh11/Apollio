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
        if email.isEmpty { return "Email address is required" }
        if !isValidEmail(email) { return "Enter a valid email address" }
        return nil
    }

    /// At least 8 characters and at least one number.
    static func isStrongPassword(_ value: String) -> Bool {
        value.count >= minimumPasswordLength && value.contains(where: \.isNumber)
    }
}
