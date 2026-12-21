//
//  SessionManager.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation
import Observation

/// Single source of truth for who is signed in, player or administrator.
/// Created once in ApollioApp and shared through the SwiftUI environment:
///     @Environment(SessionManager.self) private var session
/// RootView uses `currentUser` and its `role` to choose the Welcome flow,
/// the admin flow or the main tabs.
@Observable
final class SessionManager {
    private(set) var currentUser: AppUser?
    /// True until `restoreSession()` has finished (used by the splash screen).
    private(set) var isRestoring = true

    var isSignedIn: Bool { currentUser != nil }
    var isPlayerSignedIn: Bool { currentUser?.role == .player }

    private let authService: any AuthService

    init(authService: any AuthService) {
        self.authService = authService
    }

    /// Restores the previous session at launch.
    /// Only player sessions are restored for now: the admin flow always starts at
    /// Administrator Login until it can take over an existing admin session.
    func restoreSession() async {
        defer { isRestoring = false }
        guard let user = await authService.restoreSession() else { return }
        guard user.role == .player, (try? check(user, signingInAs: .player)) != nil else {
            try? authService.signOut()
            return
        }
        currentUser = user
    }

    /// Signs in on the player Login (`.player`) or Administrator Login (`.admin`).
    /// An account with the other role, or a suspended or removed account,
    /// is signed out again and an error explains why.
    func signIn(email: String, password: String, as role: UserRole = .player) async throws {
        let user = try await authService.signIn(email: normalized(email), password: password)
        do {
            try check(user, signingInAs: role)
        } catch {
            try? authService.signOut()
            throw error
        }
        currentUser = user
    }

    func signUp(fullName: String, email: String, password: String) async throws {
        currentUser = try await authService.signUp(
            fullName: InputValidator.trimmed(fullName),
            email: normalized(email),
            password: password
        )
    }

    func sendPasswordReset(to email: String) async throws {
        try await authService.sendPasswordReset(to: normalized(email))
    }

    func changePassword(current: String, new: String) async throws {
        try await authService.changePassword(current: current, new: new)
    }

    /// Saves a new name and username, and updates `currentUser` so every screen shows them.
    func updateProfile(fullName: String, username: String) async throws {
        currentUser = try await authService.updateProfile(
            fullName: InputValidator.trimmed(fullName),
            username: InputValidator.normalizedUsername(username)
        )
    }

    /// Saves a profile picture shrunk by ProfilePhoto, or removes it when nil.
    func updatePhoto(_ photo: Data?) async throws {
        try await authService.updatePhoto(photo)
        currentUser?.photo = photo
    }

    /// Shows progress saved by ProgressService (XP, level, streak, wins) on every screen.
    func showProgress(from updated: AppUser) {
        guard currentUser?.id == updated.id else { return }
        currentUser?.takeProgress(from: updated)
    }

    /// Deletes the account and its profile, then ends the session.
    func deleteAccount(password: String) async throws {
        try await authService.deleteAccount(password: password)
        currentUser = nil
    }

    func signOut() throws {
        try authService.signOut()
        currentUser = nil
    }

    // MARK: Helpers

    private func check(_ user: AppUser, signingInAs role: UserRole) throws {
        switch user.status {
        case .active: break
        case .suspended: throw AuthError.accountSuspended
        case .removed: throw AuthError.accountRemoved
        }
        guard user.role == role else {
            throw role == .admin ? AuthError.notAnAdministrator : AuthError.useAdministratorLogin
        }
    }

    private func normalized(_ email: String) -> String {
        InputValidator.trimmed(email).lowercased()
    }
}

extension SessionManager {
    /// Fresh mock-backed session for SwiftUI previews.
    static var preview: SessionManager {
        SessionManager(authService: MockAuthService(delay: .milliseconds(500)))
    }
}
