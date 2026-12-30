//
//  EmailChangeService.swift
//  Apollio
//
//  Created by Zahra on 30/12/2026.
//
//  Changing the login email. Firebase never switches the email by itself: it sends a link to the NEW
//  address, and the email changes only after the person taps that link (that is the "verification").
//  Used by the admin AND the player settings.
//

import Foundation
import FirebaseAuth

protocol EmailChangeService: Sendable {
    /// Checks the password, then sends the verification link to `newEmail`.
    func requestEmailChange(currentPassword: String, newEmail: String) async throws
}

nonisolated enum EmailChangeError: LocalizedError, Equatable {
    case wrongPassword
    case emailTaken
    case invalidEmail
    case notSignedIn
    case tooManyAttempts
    case offline

    var errorDescription: String? {
        switch self {
        case .wrongPassword:   "Current password is incorrect"
        case .emailTaken:      "This email is already used by another account."
        case .invalidEmail:    "Enter a valid email address"
        case .notSignedIn:     "Please log in again and try once more."
        case .tooManyAttempts: "Too many tries. Please wait a little and try again."
        case .offline:         "Check your internet connection and try again."
        }
    }
}

/// Real Firebase: checks the password again, then sends the link to the new email.
@MainActor
final class FirebaseEmailChangeService: EmailChangeService {
    func requestEmailChange(currentPassword: String, newEmail: String) async throws {
        guard let user = Auth.auth().currentUser, let oldEmail = user.email else {
            throw EmailChangeError.notSignedIn
        }
        do {
            // Firebase wants a recent login before it changes an email.
            let credential = EmailAuthProvider.credential(withEmail: oldEmail, password: currentPassword)
            try await user.reauthenticate(with: credential)
            try await user.sendEmailVerification(beforeUpdatingEmail: newEmail)
        } catch {
            throw Self.mapped(error)
        }
    }

    private static func mapped(_ error: Error) -> Error {
        let nsError = error as NSError
        guard nsError.domain == AuthErrors.domain, let code = AuthErrorCode(rawValue: nsError.code) else { return error }
        switch code {
        case .wrongPassword, .invalidCredential, .userMismatch: return EmailChangeError.wrongPassword
        case .emailAlreadyInUse:                                 return EmailChangeError.emailTaken
        case .invalidEmail:                                      return EmailChangeError.invalidEmail
        case .tooManyRequests:                                   return EmailChangeError.tooManyAttempts
        case .networkError:                                      return EmailChangeError.offline
        case .requiresRecentLogin, .userNotFound, .userTokenExpired: return EmailChangeError.notSignedIn
        default:                                                 return error
        }
    }
}

/// Demo / previews: pretends to send the link. Any password works except "wrong".
struct MockEmailChangeService: EmailChangeService {
    func requestEmailChange(currentPassword: String, newEmail: String) async throws {
        try await Task.sleep(for: .milliseconds(500))
        if currentPassword == "wrong" { throw EmailChangeError.wrongPassword }
    }
}

enum EmailChangeServiceFactory {
    /// Firebase when it is set up, the demo version otherwise.
    @MainActor
    static func make() -> any EmailChangeService {
        FirebaseSetup.isConfigured ? FirebaseEmailChangeService() : MockEmailChangeService()
    }
}
