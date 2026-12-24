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
///   Suspended player (shows the reason at login): suspended@apollio.com / Player123
final class MockAuthService: AuthService {
    private struct Account {
        var user: AppUser
        var password: String
    }

    /// Accounts keyed by lowercased email.
    private var accounts: [String: Account] = [
        "player@apollio.com": Account(
            user: MockAuthService.demoPlayer,
            password: "Player123"
        ),
        "admin@apollio.com": Account(
            user: AppUser(id: "admin-001", fullName: "Admin", username: "admin", email: "admin@apollio.com", role: .admin),
            password: "Admin123!"
        ),
        "suspended@apollio.com": Account(
            user: {
                var user = AppUser(id: "player-002", fullName: "Sam Ali", username: "sam", email: "suspended@apollio.com")
                user.status = .suspended
                user.statusReason = "Repeated offensive quiz titles"
                return user
            }(),
            password: "Player123"
        )
    ]
    private var signedInEmail: String?
    /// The latest profileUpdates stream for each user, so setStatus can push a change.
    private var profileStreams: [String: AsyncThrowingStream<AppUser, Error>.Continuation] = [:]

    /// Progress matches PlayRecord.samples.
    private static let demoPlayer: AppUser = {
        var user = AppUser(id: "player-001", fullName: "Alex Kareem", username: "alex", email: "player@apollio.com")
        user.xp = 145
        user.level = 2
        user.streak = 3
        user.longestStreak = 3
        user.lastPlayedDay = PlayerProgress.day(of: .now)
        user.challengesPlayed = 3
        user.stats.challengesWon = 1
        return user
    }()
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
        guard let key = signedInEmail, accounts[key]?.password == current else { throw AuthError.wrongPassword }
        accounts[key]?.password = new
    }

    func updateProfile(fullName: String, username: String) async throws -> AppUser {
        try await Task.sleep(for: delay)
        guard let key = signedInEmail, var user = accounts[key]?.user else { throw AuthError.unknown }
        let isTaken = accounts.values.contains { $0.user.id != user.id && $0.user.username == username }
        guard !isTaken else { throw AuthError.usernameTaken }
        user.fullName = fullName
        user.username = username
        accounts[key]?.user = user
        return user
    }

    func updatePhoto(_ photo: Data?) async throws {
        try await Task.sleep(for: delay)
        guard let key = signedInEmail else { throw AuthError.unknown }
        accounts[key]?.user.photo = photo
    }

    func deleteAccount(password: String) async throws {
        try await Task.sleep(for: delay)
        guard let key = signedInEmail, accounts[key]?.password == password else { throw AuthError.wrongPassword }
        accounts[key] = nil
        signedInEmail = nil
    }

    func signOut() throws {
        signedInEmail = nil
    }

    func profileUpdates(userId: String) -> AsyncThrowingStream<AppUser, Error> {
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: AppUser.self, throwing: Error.self)
        if let user = accounts.values.first(where: { $0.user.id == userId })?.user { continuation.yield(user) }
        profileStreams[userId] = continuation
        return stream
    }

    /// Stands in for a lost connection: the current profileUpdates stream fails.
    func failProfileUpdates(userId: String) {
        profileStreams[userId]?.finish(throwing: AuthError.network)
        profileStreams[userId] = nil
    }

    /// Stands in for an admin suspending, removing or reactivating an account (tests and previews).
    func setStatus(_ status: AppUser.Status, reason: String?, userId: String) {
        guard let key = accounts.first(where: { $0.value.user.id == userId })?.key else { return }
        accounts[key]?.user.status = status
        accounts[key]?.user.statusReason = reason
        if let user = accounts[key]?.user { profileStreams[userId]?.yield(user) }
    }

    private func key(for email: String) -> String {
        InputValidator.trimmed(email).lowercased()
    }
}
