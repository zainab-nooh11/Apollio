//
//  ChangeEmailViewModel.swift
//  Apollio
//
//  Created by Zahra on 30/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class ChangeEmailViewModel {
    enum Field: Hashable {
        case password, newEmail, confirm
    }

    // Input
    var currentPassword = ""
    var newEmail = ""
    var confirmEmail = ""

    // State
    var passwordError: String?
    var newEmailError: String?
    var confirmError: String?
    private(set) var authError: String?
    private(set) var isLoading = false
    /// Becomes true after the link was sent (the view shows a "Check your new email" alert).
    var didSucceed = false
    /// The address the link was sent to (shown in the alert).
    private(set) var sentTo = ""

    private let service: any EmailChangeService
    private let currentEmail: String

    init(service: any EmailChangeService, currentEmail: String) {
        self.service = service
        self.currentEmail = currentEmail
    }

    private var trimmedNewEmail: String { InputValidator.trimmed(newEmail).lowercased() }

    /// Checks all three fields and returns the first one with a problem.
    @discardableResult
    func validate() -> Field? {
        passwordError = currentPassword.isEmpty ? L("Please enter your current password") : nil

        if trimmedNewEmail.isEmpty {
            newEmailError = L("Enter a new email")
        } else if !InputValidator.isValidEmail(trimmedNewEmail) {
            newEmailError = L("Enter a valid email address")
        } else if trimmedNewEmail == currentEmail.lowercased() {
            newEmailError = L("That is already your email")
        } else {
            newEmailError = nil
        }

        confirmError = InputValidator.trimmed(confirmEmail).lowercased() == trimmedNewEmail ? nil : L("Emails don't match")

        if passwordError != nil { return .password }
        if newEmailError != nil { return .newEmail }
        if confirmError != nil { return .confirm }
        return nil
    }

    func submit() async {
        guard !isLoading else { return }
        authError = nil
        guard validate() == nil else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            try await service.requestEmailChange(currentPassword: currentPassword, newEmail: trimmedNewEmail)
            sentTo = trimmedNewEmail
            currentPassword = ""
            newEmail = ""
            confirmEmail = ""
            didSucceed = true
        } catch EmailChangeError.wrongPassword {
            passwordError = L("Current password is incorrect")
        } catch EmailChangeError.emailTaken {
            newEmailError = L("This email is already used by another account.")
        } catch EmailChangeError.invalidEmail {
            newEmailError = L("Enter a valid email address")
        } catch {
            if let known = error as? EmailChangeError, let text = known.errorDescription {
                authError = L(text)
            } else {
                authError = L("Something went wrong. Please try again.")
            }
        }
    }
}
