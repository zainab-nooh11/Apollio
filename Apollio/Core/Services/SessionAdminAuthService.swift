//
//  SessionAdminAuthService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Connects the admin feature to the shared login.
/// It implements the admin feature's AdminAuthService by calling SessionManager,
/// so admins and players use the same Firebase account system and role check
/// (users/{uid}.role == "admin"). RootView passes it to AdminFlowView.
final class SessionAdminAuthService: AdminAuthService {
    private let session: SessionManager

    init(session: SessionManager) {
        self.session = session
    }

    func signIn(email: String, password: String) async throws -> AdminUser {
        do {
            try await session.signIn(email: email, password: password, as: .admin)
        } catch {
            throw Self.mapped(error)
        }
        guard let user = session.currentUser else { throw AdminAuthError.invalidCredentials }
        return AdminUser(id: user.id, displayName: user.fullName, email: user.email)
    }

    func signOut() throws {
        try session.signOut()
    }

    func changePassword(current: String, new: String) async throws {
        do {
            try await session.changePassword(current: current, new: new)
        } catch {
            throw Self.mapped(error)
        }
    }

    func deleteAccount(password: String) async throws {
        do {
            try await session.deleteAccount(password: password)
        } catch {
            throw Self.mapped(error)
        }
    }

    func sendPasswordReset(email: String) async throws {
        do {
            try await session.sendPasswordReset(to: email)
        } catch {
            throw Self.mapped(error)
        }
    }

    /// Uses the admin feature's own errors where they exist, so its screens react as designed.
    private static func mapped(_ error: Error) -> Error {
        switch error as? AuthError {
        case .invalidCredentials: AdminAuthError.invalidCredentials
        case .notAnAdministrator: AdminAuthError.notAnAdministrator
        case .wrongPassword: AdminAuthError.wrongPassword
        case .network: AdminAuthError.network
        default: error
        }
    }
}
