//
//  SessionManager.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation
import Observation

/// Single source of truth for who is signed in. Created once in ApollioApp and
/// shared through the SwiftUI environment:
///     @Environment(SessionManager.self) private var session
/// Root navigation (Stage 5) watches `currentUser` to switch between the
/// Welcome flow and the main tabs.
@Observable
final class SessionManager {
    private(set) var currentUser: AppUser?
    /// True until `restoreSession()` has finished (used by the splash screen).
    private(set) var isRestoring = true

    var isSignedIn: Bool { currentUser != nil }

    private let authService: any AuthService

    init(authService: any AuthService) {
        self.authService = authService
    }

    /// Restores the previous session at launch.
    func restoreSession() async {
        currentUser = await authService.restoreSession()
        isRestoring = false
    }

    func signIn(email: String, password: String) async throws {
        currentUser = try await authService.signIn(email: normalized(email), password: password)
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

    func signOut() throws {
        try authService.signOut()
        currentUser = nil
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
