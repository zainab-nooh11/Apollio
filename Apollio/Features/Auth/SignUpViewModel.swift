//
//  SignUpViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import Foundation
import Observation

/// State and logic for SignUpView: input, validation, loading and error messages.
@Observable
final class SignUpViewModel {
    enum Field: Hashable, CaseIterable {
        case fullName, email, password, confirmPassword
    }

    /// Messages from the Figma error states.
    private enum Message {
        static let fullNameRequired = "Full name is required"
        static let emailRequired = "Email address is required"
        static let emailInvalid = "Enter a valid email address"
        static let passwordRequired = "Password is required"
        static let passwordWeak = "Use at least \(InputValidator.minimumPasswordLength) characters with a number"
        static let confirmRequired = "Please confirm your password"
        static let passwordsMismatch = "Passwords don't match"
    }

    // MARK: Input
    // Only real edits react (SwiftUI may write the same text back when focus changes).
    // A field that is showing an error is re-checked as the user types, so the
    // message stays until the input is valid.

    var fullName = "" {
        didSet { if fullName != oldValue { inputChanged(.fullName) } }
    }
    var email = "" {
        didSet { if email != oldValue { inputChanged(.email) } }
    }
    var password = "" {
        didSet { if password != oldValue { inputChanged(.password) } }
    }
    var confirmPassword = "" {
        didSet { if confirmPassword != oldValue { inputChanged(.confirmPassword) } }
    }

    // MARK: Output

    private(set) var fullNameError: String?
    private(set) var emailError: String?
    private(set) var passwordError: String?
    private(set) var confirmPasswordError: String?
    /// Error from the sign-up attempt itself (e.g. network problem).
    private(set) var authError: String?
    private(set) var isLoading = false

    /// Supporting line under the title. Changes to guide the user (Figma: SignUp error states).
    var subtitle: String {
        if passwordError == Message.passwordWeak { return "Choose a stronger password." }
        if confirmPasswordError == Message.passwordsMismatch { return "Make sure both passwords match." }
        return "Sign up to start learning and challenging."
    }

    private let onSuccess: () -> Void

    init(onSuccess: @escaping () -> Void = {}) {
        self.onSuccess = onSuccess
    }

    // MARK: Actions

    /// Validates the form and creates the account.
    /// Returns the first invalid field, so the view can move the cursor there.
    @discardableResult
    func signUp() async -> Field? {
        guard !isLoading else { return nil }
        authError = nil

        if let invalidField = validate() { return invalidField }

        isLoading = true
        defer { isLoading = false }

        do {
            try await createAccount()
            onSuccess()
        } catch is CancellationError {
            // The screen was closed while signing up. Nothing to show.
        } catch {
            authError = (error as? LocalizedError)?.errorDescription
                ?? "Something went wrong. Please try again."
        }
        return nil
    }

    // MARK: Validation

    /// Checks every field, sets their messages, and returns the first invalid one.
    @discardableResult
    func validate() -> Field? {
        for field in Field.allCases {
            setError(message(for: field), for: field)
        }
        return Field.allCases.first { error(for: $0) != nil }
    }

    /// The rule for each field. Returns nil when the field is valid.
    private func message(for field: Field) -> String? {
        switch field {
        case .fullName:
            return InputValidator.trimmed(fullName).isEmpty ? Message.fullNameRequired : nil
        case .email:
            let trimmedEmail = InputValidator.trimmed(email)
            if trimmedEmail.isEmpty { return Message.emailRequired }
            if !InputValidator.isValidEmail(trimmedEmail) { return Message.emailInvalid }
            return nil
        case .password:
            if password.isEmpty { return Message.passwordRequired }
            if !InputValidator.isStrongPassword(password) { return Message.passwordWeak }
            return nil
        case .confirmPassword:
            if confirmPassword.isEmpty { return Message.confirmRequired }
            if confirmPassword != password { return Message.passwordsMismatch }
            return nil
        }
    }

    func error(for field: Field) -> String? {
        switch field {
        case .fullName: fullNameError
        case .email: emailError
        case .password: passwordError
        case .confirmPassword: confirmPasswordError
        }
    }

    private func setError(_ message: String?, for field: Field) {
        switch field {
        case .fullName: fullNameError = message
        case .email: emailError = message
        case .password: passwordError = message
        case .confirmPassword: confirmPasswordError = message
        }
    }

    private func inputChanged(_ field: Field) {
        authError = nil
        if error(for: field) != nil {
            setError(message(for: field), for: field)
        }
        // Fixing the password can also fix (or break) the "Passwords don't match" error.
        if field == .password, confirmPasswordError != nil {
            setError(message(for: .confirmPassword), for: .confirmPassword)
        }
    }

    // MARK: Account creation

    /// Placeholder until the shared AuthService is added (Stage 4).
    /// It waits briefly so the loading state can be tested, then succeeds.
    private func createAccount() async throws {
        try await Task.sleep(for: .seconds(1))
    }
}
