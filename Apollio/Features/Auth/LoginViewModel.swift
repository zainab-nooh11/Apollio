//
//  LoginViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import Foundation
import Observation

/// State and logic for LoginView: input, validation, loading and error messages.
/// The view only displays this state and forwards user actions.
@Observable
final class LoginViewModel {
    enum Field: Hashable {
        case email, password
    }

    // MARK: Input
    // Only real edits react (SwiftUI may write the same text back when focus changes).
    // A field that is showing an error is re-checked as the user types, so the
    // message stays until the input is valid.

    var email = "" {
        didSet { if email != oldValue { inputChanged(.email) } }
    }
    var password = "" {
        didSet { if password != oldValue { inputChanged(.password) } }
    }

    // MARK: Output

    private(set) var emailError: String?
    private(set) var passwordError: String?
    /// Error from the sign-in attempt itself (e.g. wrong email or password).
    private(set) var authError: String?
    /// Set when the account is suspended or removed, so the screen offers Contact Support.
    private(set) var blockedAccountError: AuthError?
    private(set) var isLoading = false

    /// Wrong email or password: both fields get a red border (Figma: Login-InvalidCredentials).
    /// Other failures (e.g. no connection) only show the banner.
    private(set) var highlightsFields = false

    private let session: SessionManager
    private let onSuccess: () -> Void

    init(session: SessionManager, onSuccess: @escaping () -> Void = {}) {
        self.session = session
        self.onSuccess = onSuccess
    }

    // MARK: Actions

    /// Validates the form and signs in.
    /// Returns the first invalid field, so the view can move the cursor there.
    @discardableResult
    func login() async -> Field? {
        guard !isLoading else { return nil }
        authError = nil
        blockedAccountError = nil
        highlightsFields = false

        if let invalidField = validate() { return invalidField }

        isLoading = true
        defer { isLoading = false }

        do {
            try await session.signIn(email: email, password: password)
            onSuccess()
        } catch is CancellationError {
            // The screen was closed while signing in. Nothing to show.
        } catch {
            authError = (error as? LocalizedError)?.errorDescription ?? AuthError.unknown.errorDescription
            highlightsFields = (error as? AuthError) == .invalidCredentials
            blockedAccountError = (error as? AuthError).flatMap { $0.isAccountBlocked ? $0 : nil }
        }
        return nil
    }

    // MARK: Validation

    /// Checks both fields, sets their messages, and returns the first invalid one.
    @discardableResult
    func validate() -> Field? {
        emailError = emailMessage()
        passwordError = passwordMessage()

        if emailError != nil { return .email }
        if passwordError != nil { return .password }
        return nil
    }

    private func emailMessage() -> String? {
        InputValidator.emailMessage(for: email)
    }

    /// Login only checks that a password was entered. Strength rules apply at sign up.
    private func passwordMessage() -> String? {
        password.isEmpty ? "Password is required" : nil
    }

    private func inputChanged(_ field: Field) {
        authError = nil
        blockedAccountError = nil
        highlightsFields = false
        switch field {
        case .email where emailError != nil: emailError = emailMessage()
        case .password where passwordError != nil: passwordError = passwordMessage()
        default: break
        }
    }
}
