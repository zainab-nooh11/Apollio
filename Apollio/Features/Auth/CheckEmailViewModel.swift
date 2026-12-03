//
//  CheckEmailViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import Foundation
import Observation

/// State and logic for CheckEmailView: resending the reset email with a short wait between sends.
@Observable
final class CheckEmailViewModel {
    /// Seconds the user must wait between sends, so the button can't be spammed.
    static let resendCooldown: TimeInterval = 30

    let email: String

    private(set) var isResending = false
    private(set) var resendError: String?
    /// Shows the "Email resent" toast. The toast sets it back to false.
    var showsResentToast = false

    /// When the Resend button becomes available. The first email was just sent.
    private(set) var canResendAt: Date

    private let sendReset: (String) async throws -> Void

    /// - Parameter sendReset: Sends the reset email (same closure as ForgotPasswordViewModel).
    init(email: String, sendReset: @escaping (String) async throws -> Void) {
        self.email = email
        self.sendReset = sendReset
        canResendAt = .now.addingTimeInterval(Self.resendCooldown)
    }

    /// Whole seconds left before resending is allowed (0 = allowed now).
    func secondsUntilResend(at date: Date) -> Int {
        max(0, Int(canResendAt.timeIntervalSince(date).rounded(.up)))
    }

    func resend() async {
        guard !isResending, secondsUntilResend(at: .now) == 0 else { return }
        resendError = nil
        isResending = true
        defer { isResending = false }

        do {
            try await sendReset(email)
            canResendAt = .now.addingTimeInterval(Self.resendCooldown)
            showsResentToast = true
        } catch is CancellationError {
            // The screen was closed while sending. Nothing to show.
        } catch {
            resendError = (error as? LocalizedError)?.errorDescription
                ?? "We couldn't resend the email. Please try again."
        }
    }
}
