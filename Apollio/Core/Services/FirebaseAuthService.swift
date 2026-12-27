//
//  FirebaseAuthService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

/// AuthService backed by Firebase Authentication (email and password)
/// and the users/{uid} profile in Firestore. Free on the Spark plan.
/// Firebase keeps the user signed in between launches (restoreSession).
final class FirebaseAuthService: AuthService {
    private let auth = Auth.auth()
    private let userService: FirestoreUserService

    init(userService: FirestoreUserService = FirestoreUserService()) {
        self.userService = userService
    }

    func restoreSession() async -> AppUser? {
        guard let uid = auth.currentUser?.uid else { return nil }
        return try? await userService.fetchUser(id: uid)
    }

    func profileUpdates(userId: String) -> AsyncThrowingStream<AppUser, Error> {
        userService.updates(of: userId)
    }

    func signIn(email: String, password: String) async throws -> AppUser {
        do {
            let result = try await auth.signIn(withEmail: email, password: password)
            return try await profile(for: result.user.uid)
        } catch {
            throw Self.mapped(error)
        }
    }

    func signUp(fullName: String, email: String, password: String) async throws -> AppUser {
        do {
            let result = try await auth.createUser(withEmail: email, password: password)
            do {
                return try await userService.createPlayer(id: result.user.uid, fullName: fullName, email: email)
            } catch {
                // Don't leave a login without a profile: undo the account and let the user retry.
                try? await result.user.delete()
                throw error
            }
        } catch {
            throw Self.mapped(error)
        }
    }

    func sendPasswordReset(to email: String) async throws {
        do {
            try await auth.sendPasswordReset(withEmail: email)
        } catch let error as NSError where Self.authCode(of: error) == .userNotFound {
            // Same result as success, so the app never reveals which emails are registered.
        } catch {
            throw Self.mapped(error)
        }
    }

    func changePassword(current: String, new: String) async throws {
        do {
            let user = try await reauthenticate(password: current)
            try await user.updatePassword(to: new)
        } catch {
            throw Self.mapped(error, wrongPassword: .wrongPassword)
        }
    }

    func updateProfile(fullName: String, username: String) async throws -> AppUser {
        do {
            guard let uid = auth.currentUser?.uid else { throw AuthError.unknown }
            // The stored profile, so the username that gets released is the current one.
            guard let user = try await userService.fetchUser(id: uid) else { throw AuthError.profileNotFound }
            return try await userService.updateProfile(user, fullName: fullName, username: username)
        } catch {
            throw Self.mapped(error)
        }
    }

    func updatePhoto(_ photo: Data?) async throws {
        do {
            guard let uid = auth.currentUser?.uid else { throw AuthError.unknown }
            try await userService.updatePhoto(photo, of: uid)
        } catch {
            throw Self.mapped(error)
        }
    }

    func deleteAccount(password: String) async throws {
        do {
            let user = try await reauthenticate(password: password)
            if let profile = try await userService.fetchUser(id: user.uid) {
                try await userService.deleteUser(profile)
            }
            try await user.delete()
        } catch {
            throw Self.mapped(error, wrongPassword: .wrongPassword)
        }
    }

    func signOut() throws {
        try auth.signOut()
    }

    // MARK: Helpers

    /// Loads users/{uid}. If it can't be loaded, signs out again so the app
    /// never has a Firebase login without a profile.
    private func profile(for uid: String) async throws -> AppUser {
        do {
            guard let user = try await userService.fetchUser(id: uid) else { throw AuthError.profileNotFound }
            return user
        } catch {
            try? auth.signOut()
            throw error
        }
    }

    /// Firebase asks for the password again before sensitive changes.
    private func reauthenticate(password: String) async throws -> User {
        guard let user = auth.currentUser, let email = user.email else { throw AuthError.unknown }
        let credential = EmailAuthProvider.credential(withEmail: email, password: password)
        try await user.reauthenticate(with: credential)
        return user
    }

    private static func authCode(of error: NSError) -> AuthErrorCode? {
        error.domain == AuthErrors.domain ? AuthErrorCode(rawValue: error.code) : nil
    }

    /// Turns Firebase errors into AuthError, so screens show friendly messages.
    /// - Parameter wrongPassword: What a wrong password means here
    ///   (`.invalidCredentials` on Login, `.wrongPassword` when re-entering it).
    private static func mapped(_ error: Error, wrongPassword: AuthError = .invalidCredentials) -> Error {
        if error is AuthError { return error }
        let nsError = error as NSError

        if let code = authCode(of: nsError) {
            switch code {
            case .wrongPassword, .invalidCredential, .userNotFound, .invalidEmail: return wrongPassword
            case .emailAlreadyInUse: return AuthError.emailAlreadyInUse
            case .weakPassword: return AuthError.weakPassword
            case .tooManyRequests: return AuthError.tooManyAttempts
            case .userDisabled: return AuthError.accountSuspended(reason: nil)
            case .networkError: return AuthError.network
            default: return AuthError.unknown
            }
        }
        if nsError.domain == FirestoreErrorDomain, nsError.code == FirestoreErrorCode.unavailable.rawValue {
            return AuthError.network
        }
        return AuthError.unknown
    }
}
