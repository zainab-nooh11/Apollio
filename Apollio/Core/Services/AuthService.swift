//
//  AuthService.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation

/// Player authentication, independent of the backend.
/// MockAuthService is used until Firebase is configured; a FirebaseAuthService
/// will implement this same protocol, so no ViewModel or view needs to change.
protocol AuthService: AnyObject {
    /// The user from a previous launch, if they are still signed in.
    func restoreSession() async -> AppUser?
    func signIn(email: String, password: String) async throws -> AppUser
    func signUp(fullName: String, email: String, password: String) async throws -> AppUser
    /// Sends a reset link. Succeeds even if no account uses the email,
    /// so the app never reveals which emails are registered.
    func sendPasswordReset(to email: String) async throws
    func signOut() throws
}

/// Errors any AuthService can throw. Messages use the Figma wording.
enum AuthError: LocalizedError, Equatable {
    case invalidCredentials
    case emailAlreadyInUse
    case weakPassword
    case network
    case unknown

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: "The email or password is incorrect."
        case .emailAlreadyInUse:  "This email is already registered"
        case .weakPassword:       "Use at least \(InputValidator.minimumPasswordLength) characters with a number"
        case .network:            "Check your internet connection and try again."
        case .unknown:            "Something went wrong. Please try again."
        }
    }
}
