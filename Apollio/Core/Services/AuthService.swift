//
//  AuthService.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation

/// Authentication for players and administrators, independent of the backend.
/// FirebaseAuthService is used when Firebase is configured; MockAuthService
/// is used for previews and when GoogleService-Info.plist is missing.
/// Role and status checks happen in SessionManager, so they apply to both.
protocol AuthService: AnyObject {
    /// The user from a previous launch, if they are still signed in.
    func restoreSession() async -> AppUser?
    func signIn(email: String, password: String) async throws -> AppUser
    /// Creates a player account with a unique username generated from the email.
    func signUp(fullName: String, email: String, password: String) async throws -> AppUser
    /// Sends a reset link. Succeeds even if no account uses the email,
    /// so the app never reveals which emails are registered.
    func sendPasswordReset(to email: String) async throws
    /// Checks the current password, then sets the new one.
    /// Throws `AuthError.wrongPassword` if the current one is wrong.
    func changePassword(current: String, new: String) async throws
    /// Changes the signed-in user's name and username, and returns the updated profile.
    /// Throws `AuthError.usernameTaken` if someone else has the username; nothing changes then.
    func updateProfile(fullName: String, username: String) async throws -> AppUser
    /// Saves the profile picture (already shrunk by ProfilePhoto), or removes it when nil.
    func updatePhoto(_ photo: Data?) async throws
    /// Checks the password, then permanently deletes the signed-in account and its profile.
    func deleteAccount(password: String) async throws
    func signOut() throws
    /// The signed-in user's profile now and after every change, so SessionManager can end the
    /// session as soon as an admin suspends or removes the account. Reads only the user's own
    /// profile (users/{uid}, which the rules allow just for the owner and admins). Finishes if
    /// the profile is deleted. Stop listening by cancelling the task that reads it.
    func profileUpdates(userId: String) -> AsyncThrowingStream<AppUser, Error>
}

/// Errors any AuthService (or SessionManager) can throw. Messages use the Figma wording where it exists.
enum AuthError: LocalizedError, Equatable {
    case invalidCredentials
    case emailAlreadyInUse
    case usernameTaken
    case weakPassword
    case wrongPassword
    case tooManyAttempts
    /// An administrator tried the player Login.
    case useAdministratorLogin
    /// A player tried the Administrator Login.
    case notAnAdministrator
    /// The admin's reason (users/{uid}.statusReason), if they gave one.
    case accountSuspended(reason: String?)
    case accountRemoved(reason: String?)
    /// Signed in, but users/{uid} doesn't exist.
    case profileNotFound
    case network
    case unknown

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:    L("The email or password is incorrect.")
        case .emailAlreadyInUse:     L("This email is already registered")
        case .usernameTaken:         L("That username is already taken")
        case .weakPassword:          L("Use at least \(InputValidator.minimumPasswordLength) characters with a number")
        case .wrongPassword:         L("That password is incorrect.")
        case .tooManyAttempts:       L("Too many attempts. Please wait a moment and try again.")
        case .useAdministratorLogin: L("This is an administrator account. Use Administrator Login instead.")
        case .notAnAdministrator:    L("This account doesn't have administrator access.")
        case .accountSuspended(let reason):
            L("Your account has been suspended.") + Self.reasonText(reason)
        case .accountRemoved(let reason):
            L("This account is no longer available.") + Self.reasonText(reason)
        case .profileNotFound:       L("We couldn't load your account details. Please try again.")
        case .network:               L("Check your internet connection and try again.")
        case .unknown:               L("Something went wrong. Please try again.")
        }
    }

    /// " Reason: …" with the admin's reason, or nothing when there's none.
    private static func reasonText(_ reason: String?) -> String {
        guard let reason = reason?.trimmingCharacters(in: .whitespacesAndNewlines), !reason.isEmpty else { return "" }
        return L(" Reason: \(reason)") + (reason.last.map { ".!?".contains($0) } == true ? "" : ".")
    }
}
