//
//  MockAuthService.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation

/// In-memory AuthService for previews, and for running the app without
/// GoogleService-Info.plist. Accounts created with Sign Up last until the app is closed.
///
/// Demo accounts:
///   Player: player@apollio.com / Player123
///   Admin:  admin@apollio.com  / Admin123!
final class MockAuthService: AuthService {
    private struct Account {
        var user: AppUser
        var password: String
    }

    /// Accounts keyed by lowercased email.
    private var accounts: [String: Account] = [
        "player@apollio.com": Account(
            user: AppUser(id: "player-001", fullName: "Alex Kareem", username: "alex", email: "player@apollio.com"),
            password: "Player123"
        ),
        "admin@apollio.com": Account(
            user: AppUser(id: "admin-001", fullName: "Admin", username: "admin", email: "admin@apollio.com", role: .admin),
            password: "Admin123!"
        )
    ]
    private var signedInEmail: String?
    private let delay: Duration

    /// - Parameter delay: Simulated network time, so loading states are visible.
    init(delay: Duration = .milliseconds(800)) {
        self.delay = delay
    }

    func restoreSession() async -> AppUser? {
        signedInEmail.flatMap { accounts[$0]?.user }
    }

    func signIn(email: String, password: String) async throws -> AppUser {
        try await Task.sleep(for: delay)
        let key = key(for: email)
        guard let account = accounts[key], account.password == password else {
            throw AuthError.invalidCredentials
        }
        signedInEmail = key
        return account.user
    }

    func signUp(fullName: String, email: String, password: String) async throws -> AppUser {
        try await Task.sleep(for: delay)
        let key = key(for: email)
        guard accounts[key] == nil else { throw AuthError.emailAlreadyInUse }
        guard InputValidator.isStrongPassword(password) else { throw AuthError.weakPassword }

        let taken = Set(accounts.values.map(\.user.username))
        let username = UsernameGenerator.candidates(fromEmail: key).first { !taken.contains($0) } ?? UUID().uuidString
        let user = AppUser(id: UUID().uuidString, fullName: fullName, username: username, email: key)
        accounts[key] = Account(user: user, password: password)
        signedInEmail = key
        return user
    }

    func sendPasswordReset(to email: String) async throws {
        try await Task.sleep(for: delay)
        // Nothing to send in the mock. Succeeds for any address (see AuthService).
    }

    func changePassword(current: String, new: String) async throws {
        try await Task.sleep(for: delay)
        guard let user = signedInUser, var account = accounts[key(for: user.email)] else {
            throw AuthError.unknown
        }
        guard account.password == current else { throw AuthError.invalidCredentials }
        guard InputValidator.isStrongPassword(new) else { throw AuthError.weakPassword }

        account.password = new
        accounts[key(for: user.email)] = account
    }

    func deleteAccount(password: String) async throws {
        try await Task.sleep(for: delay)
        guard let user = signedInUser, let account = accounts[key(for: user.email)] else {
            throw AuthError.unknown
        }
        guard account.password == password else { throw AuthError.invalidCredentials }

        accounts[key(for: user.email)] = nil
        signedInUser = nil
    }

    private func key(for email: String) -> String {
        InputValidator.trimmed(email).lowercased()
    }

    func signOut() throws {
        signedInEmail = nil
    }

    private func key(for email: String) -> String {
        InputValidator.trimmed(email).lowercased()
    }
}
