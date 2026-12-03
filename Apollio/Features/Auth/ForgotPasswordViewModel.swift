//
//  ForgotPasswordViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation
import Observation

/// State and logic for ForgotPasswordView: email validation and sending the reset link.
@Observable
final class ForgotPasswordViewModel {
    /// Only real edits react. A field showing an error is re-checked as the user types.
    var email: String {
        didSet {
            guard email != oldValue else { return }
            sendError = nil
            if emailError != nil { emailError = InputValidator.emailMessage(for: email) }
        }
    }

    private(set) var emailError: String?
    /// Error from the send attempt itself (e.g. network problem).
    private(set) var sendError: String?
    private(set) var isLoading = false

    private let onSent: (String) -> Void

    /// - Parameters:
    ///   - email: Pre-filled address, e.g. what the user typed on the Login screen.
    ///   - onSent: Called with the address once the link is sent (go to Check Email).
    init(email: String = "", onSent: @escaping (String) -> Void = { _ in }) {
        self.email = email
        self.onSent = onSent
    }

    /// Validates the email and sends the reset link.
    /// Returns false when the email is invalid, so the view can focus the field.
    @discardableResult
    func sendResetLink() async -> Bool {
        guard !isLoading else { return true }
        sendError = nil

        emailError = InputValidator.emailMessage(for: email)
        guard emailError == nil else { return false }

        isLoading = true
        defer { isLoading = false }

        let address = InputValidator.trimmed(email)
        do {
            try await sendPasswordReset(to: address)
            onSent(address)
        } catch is CancellationError {
            // The screen was closed while sending. Nothing to show.
        } catch {
            sendError = (error as? LocalizedError)?.errorDescription
                ?? "We couldn't send the email. Please try again."
        }
        return true
    }

    /// Placeholder until the shared AuthService is added (Stage 4).
    /// It waits briefly so the loading state can be tested, then succeeds.
    private func sendPasswordReset(to email: String) async throws {
        try await Task.sleep(for: .seconds(1))
    }
}
