//
//  MockAuthService.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation

/// In-memory AuthService for development and previews, until Firebase is configured.
/// Accounts created with Sign Up work for Login until the app is closed.
///
/// Demo account:  player@apollio.com  /  Player123
final class MockAuthService: AuthService {
    private struct Account {
        var user: AppUser
        var password: String
    }

    /// Accounts keyed by lowercased email.
    private var accounts: [String: Account] = [
        "player@apollio.com": Account(
            user: AppUser(id: "player-001", fullName: "Alex Kareem", email: "player@apollio.com"),
            password: "Player123"
        )
    ]
    private var signedInUser: AppUser?
    private let delay: Duration

    /// - Parameter delay: Simulated network time, so loading states are visible.
    init(delay: Duration = .milliseconds(800)) {
        self.delay = delay
    }

    func restoreSession() async -> AppUser? {
        signedInUser
    }

    func signIn(email: String, password: String) async throws -> AppUser {
        try await Task.sleep(for: delay)
        guard let account = accounts[key(for: email)], account.password == password else {
            throw AuthError.invalidCredentials
        }
        signedInUser = account.user
        return account.user
    }

    func signUp(fullName: String, email: String, password: String) async throws -> AppUser {
        try await Task.sleep(for: delay)
        let key = key(for: email)
        guard accounts[key] == nil else { throw AuthError.emailAlreadyInUse }
        guard InputValidator.isStrongPassword(password) else { throw AuthError.weakPassword }

        let user = AppUser(id: UUID().uuidString, fullName: fullName, email: key)
        accounts[key] = Account(user: user, password: password)
        signedInUser = user
        return user
    }

    func sendPasswordReset(to email: String) async throws {
        try await Task.sleep(for: delay)
        // Nothing to send in the mock. Succeeds for any address (see AuthService).
    }

    func signOut() throws {
        signedInUser = nil
    }

    private func key(for email: String) -> String {
        InputValidator.trimmed(email).lowercased()
    }
}
