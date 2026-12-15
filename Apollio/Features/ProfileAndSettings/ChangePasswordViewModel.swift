//
//  ChangePasswordViewModel.swift
//  Apollio
//
//  Created by Zahra on 03/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class ChangePasswordViewModel {
    enum Field: Hashable {
        case current, new, confirm
    }

    // Input
    var currentPassword = ""
    var newPassword = ""
    var confirmPassword = ""

    // State
    var currentError: String?
    var newError: String?
    var confirmError: String?
    private(set) var authError: String?
    private(set) var isLoading = false
    /// Becomes true after a successful change (the view shows a "Password updated" alert).
    var didSucceed = false

    private let authService: any AdminAuthService

    init(authService: any AdminAuthService) {
        self.authService = authService
    }

    /// Checks all three fields and returns the first one with a problem.
    @discardableResult
    func validate() -> Field? {
        currentError = currentPassword.isEmpty ? L("Please enter your current password") : nil

        if newPassword.isEmpty {
            newError = L("Enter a new password")
        } else if !Self.isStrong(newPassword) {
            newError = L("Use at least 8 characters with a number")
        } else if newPassword == currentPassword {
            newError = L("Choose a different password")
        } else {
            newError = nil
        }

        confirmError = confirmPassword == newPassword ? nil : L("Passwords don't match")

        if currentError != nil { return .current }
        if newError != nil { return .new }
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
            try await authService.changePassword(current: currentPassword, new: newPassword)
            currentPassword = ""
            newPassword = ""
            confirmPassword = ""
            didSucceed = true
        } catch AdminAuthError.wrongPassword {
            currentError = L("Current password is incorrect")
        } catch {
            authError = (error as? LocalizedError)?.errorDescription
                ?? L("Something went wrong. Please try again.")
        }
    }

    private static func isStrong(_ password: String) -> Bool {
        password.count >= 8 && password.contains(where: \.isNumber)
    }
}
