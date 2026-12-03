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
    private(set) var isLoading = false

    /// When the sign-in attempt fails, both fields get a red border (Figma: Login-InvalidCredentials).
    var highlightsFields: Bool { authError != nil }

    private let onSuccess: () -> Void

    init(onSuccess: @escaping () -> Void = {}) {
        self.onSuccess = onSuccess
    }

    // MARK: Actions

    /// Validates the form and signs in.
    /// Returns the first invalid field, so the view can move the cursor there.
    @discardableResult
    func login() async -> Field? {
        guard !isLoading else { return nil }
        authError = nil

        if let invalidField = validate() { return invalidField }

        isLoading = true
        defer { isLoading = false }

        do {
            try await authenticate()
            onSuccess()
        } catch is CancellationError {
            // The screen was closed while signing in. Nothing to show.
        } catch {
            authError = (error as? LocalizedError)?.errorDescription
                ?? "Something went wrong. Please try again."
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
        let trimmedEmail = InputValidator.trimmed(email)
        if trimmedEmail.isEmpty { return "Email address is required" }
        if !InputValidator.isValidEmail(trimmedEmail) { return "Enter a valid email address" }
        return nil
    }

    /// Login only checks that a password was entered. Strength rules apply at sign up.
    private func passwordMessage() -> String? {
        password.isEmpty ? "Password is required" : nil
    }

    private func inputChanged(_ field: Field) {
        authError = nil
        switch field {
        case .email where emailError != nil: emailError = emailMessage()
        case .password where passwordError != nil: passwordError = passwordMessage()
        default: break
        }
    }

    // MARK: Authentication

    /// Placeholder until the shared AuthService is added (Stage 4).
    /// It waits briefly so the loading state can be tested, then succeeds.
    private func authenticate() async throws {
        try await Task.sleep(for: .seconds(1))
    }
}
