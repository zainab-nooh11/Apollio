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
    /// Changes at every sign-in, so RootView can start the main tabs again.
    private(set) var sessionID = UUID()
    /// True until `restoreSession()` has finished (used by the splash screen).
    private(set) var isRestoring = true
    /// Why the app signed the user out by itself (suspended or removed), shown once by RootView.
    private(set) var forcedSignOut: AuthError?
    /// The signed-out account's email, for the Contact Support appeal.
    private(set) var forcedSignOutEmail = ""

    var isSignedIn: Bool { currentUser != nil }
    var isPlayerSignedIn: Bool { currentUser?.role == .player }

    private let authService: any AuthService
    /// Watches the signed-in account's status while a session is open (see `watchStatus`).
    private var statusWatch: Task<Void, Never>?

    init(authService: any AuthService) {
        self.authService = authService
    }

    /// Restores the previous session at launch.
    /// Only player sessions are restored for now: the admin flow always starts at
    /// Administrator Login until it can take over an existing admin session.
    func restoreSession() async {
        defer { isRestoring = false }
        guard let user = await authService.restoreSession() else { return }
        guard user.role == .player else {
            try? authService.signOut()
            return
        }
        do {
            try check(user, signingInAs: .player)
        } catch {
            // Suspended or removed since the last launch: say why instead of just showing Welcome.
            try? authService.signOut()
            forcedSignOut = error as? AuthError
            forcedSignOutEmail = user.email
            return
        }
        start(user)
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
        start(user)
    }

    func signUp(fullName: String, email: String, password: String) async throws {
        start(try await authService.signUp(
            fullName: InputValidator.trimmed(fullName),
            email: normalized(email),
            password: password
        ))
    }

    func sendPasswordReset(to email: String) async throws {
        try await authService.sendPasswordReset(to: normalized(email))
    }

    func changePassword(current: String, new: String) async throws {
        try await authService.changePassword(current: current, new: new)
    }

    /// Saves a new name and username, and updates `currentUser` so every screen shows them.
    func updateProfile(fullName: String, username: String) async throws {
        var updated = try await authService.updateProfile(
            fullName: InputValidator.trimmed(fullName),
            username: InputValidator.normalizedUsername(username)
        )
        updated.bahrain = currentUser?.bahrain   // Not part of the saved profile.
        currentUser = updated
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
        // Stop first, or deleting the profile would look like a removal.
        stopWatchingStatus()
        do {
            try await authService.deleteAccount(password: password)
        } catch {
            if let user = currentUser { watchStatus(of: user.id) }
            throw error
        }
        currentUser = nil
    }

    func signOut() throws {
        stopWatchingStatus()
        try authService.signOut()
        currentUser = nil
    }

    /// Call after showing the `forcedSignOut` message.
    func dismissForcedSignOut() {
        forcedSignOut = nil
    }

    // MARK: Helpers

    private func start(_ user: AppUser) {
        forcedSignOut = nil
        sessionID = UUID()
        currentUser = user
        watchStatus(of: user.id)
    }

    /// Listens to the user's own profile and signs them out as soon as an admin suspends or
    /// removes the account. One listener per session; it's removed on sign out.
    /// If the listener fails (for example after a long time offline), it starts again after a
    /// short wait, 2 s doubling to at most 60 s, and its first update rechecks the status.
    private func watchStatus(of userId: String) {
        statusWatch?.cancel()
        statusWatch = Task { [weak self, authService] in
            var retryDelay = Self.firstRetryDelay
            while !Task.isCancelled {
                do {
                    for try await user in authService.profileUpdates(userId: userId) {
                        guard let self, !Task.isCancelled, currentUser?.id == userId else { return }
                        retryDelay = Self.firstRetryDelay
                        guard user.status != .active else { continue }
                        endSession(because: user)
                        return
                    }
                    return   // The profile was deleted: nothing left to watch.
                } catch {
                    // Lost connection or a temporary error: try again below.
                }
                try? await Task.sleep(for: retryDelay)
                retryDelay = min(retryDelay * 2, Self.maximumRetryDelay)
            }
        }
    }

    private static let firstRetryDelay: Duration = .seconds(2)
    private static let maximumRetryDelay: Duration = .seconds(60)

    private func stopWatchingStatus() {
        statusWatch?.cancel()
        statusWatch = nil
    }

    /// Signs out a user who was suspended or removed while using the app, keeping the reason.
    private func endSession(because user: AppUser) {
        stopWatchingStatus()
        try? authService.signOut()
        currentUser = nil
        forcedSignOutEmail = user.email
        forcedSignOut = user.status == .removed
            ? .accountRemoved(reason: user.statusReason)
            : .accountSuspended(reason: user.statusReason)
    }

    private func check(_ user: AppUser, signingInAs role: UserRole) throws {
        switch user.status {
        case .active: break
        // The reason comes from the profile just read: owners can always read their own profile,
        // so this works before the account is signed out again, and nobody else can see it.
        case .suspended: throw AuthError.accountSuspended(reason: user.statusReason)
        case .removed: throw AuthError.accountRemoved(reason: user.statusReason)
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
