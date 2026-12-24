//
//  AdminServices.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import Foundation

// MARK: - Protocols

protocol AdminAuthService: Sendable {
    func signIn(email: String, password: String) async throws -> AdminUser
    func signOut() throws
    /// Checks the current password, then sets the new one. Throws .wrongPassword if the current one is wrong.
    func changePassword(current: String, new: String) async throws
    /// Checks the password, then permanently deletes the signed-in account.
    func deleteAccount(password: String) async throws
    /// Sends the "reset your password" email to this address.
    func sendPasswordReset(email: String) async throws
}

protocol AdminStatsService: Sendable {
    func fetchStats() async throws -> AdminStats
}

// MARK: - Mock implementations (demo / previews)

/// Remembers the password while the app is running, so you can:
/// change it → log out → log in with the NEW password.
/// Demo login:  admin@apollio.com  /  Admin123!
actor MockAdminAuthService: AdminAuthService {
    private let adminEmail = "admin@apollio.com"
    private var password = "Admin123!"
    private var isDeleted = false

    func signIn(email: String, password: String) async throws -> AdminUser {
        try await Task.sleep(for: .milliseconds(900))
        guard !isDeleted, email.lowercased() == adminEmail, password == self.password else {
            throw AdminAuthError.invalidCredentials
        }
        return AdminUser(id: "admin-001", displayName: "Admin", email: adminEmail)
    }

    nonisolated func signOut() throws {}

    func changePassword(current: String, new: String) async throws {
        try await Task.sleep(for: .milliseconds(700))
        guard current == password else { throw AdminAuthError.wrongPassword }
        password = new
    }

    func deleteAccount(password: String) async throws {
        try await Task.sleep(for: .milliseconds(700))
        guard password == self.password else { throw AdminAuthError.wrongPassword }
        isDeleted = true
    }
    /// Demo: pretends the email was sent.
    func sendPasswordReset(email: String) async throws {
        try await Task.sleep(for: .milliseconds(700))
    }
}

struct MockAdminStatsService: AdminStatsService {
    func fetchStats() async throws -> AdminStats {
        try await Task.sleep(for: .milliseconds(500))
        return AdminStats(users: 1_423, openReports: 12, liveChallenges: 37)
    }
}
