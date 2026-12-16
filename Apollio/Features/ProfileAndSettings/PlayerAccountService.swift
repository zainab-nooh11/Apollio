//
//  PlayerAccountService.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation

final class PlayerAccountService: AdminAuthService, @unchecked Sendable {
    private let session: SessionManager

    init(session: SessionManager) {
        self.session = session
    }

    /// Players sign in through the Welcome flow, never through this adapter.
    func signIn(email: String, password: String) async throws -> AdminUser {
        throw AdminAuthError.notAnAdministrator
    }

    func signOut() throws {
        try session.signOut()
    }

    func changePassword(current: String, new: String) async throws {
        do {
            try await session.changePassword(current: current, new: new)
        } catch AuthError.invalidCredentials {
            // The shared screen shows "Current password is incorrect" under the field.
            throw AdminAuthError.wrongPassword
        }
    }

    func deleteAccount(password: String) async throws {
        do {
            try await session.deleteAccount(password: password)
        } catch AuthError.invalidCredentials {
            throw AdminAuthError.wrongPassword
        }
    }

    func sendPasswordReset(email: String) async throws {
        try await session.sendPasswordReset(to: email)
    }
}
