//
//  AdminLoginViewModel.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminLoginViewModel {
    enum Field: Hashable {
        case email, password
    }

    // Input
    var email = ""
    var password = ""

    // State
    var emailError: String?
    var passwordError: String?
    private(set) var authError: String?
    private(set) var isLoading = false

    private let authService: any AdminAuthService
    private let onSuccess: (AdminUser) -> Void

    init(authService: any AdminAuthService, onSuccess: @escaping (AdminUser) -> Void) {
        self.authService = authService
        self.onSuccess = onSuccess
    }

    /// Validates both fields and returns the first invalid one (so the view can focus it).
    @discardableResult
    func validate() -> Field? {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedEmail.isEmpty {
            emailError = L("Email address is required")
        } else if !Self.isValidEmail(trimmedEmail) {
            emailError = L("Enter a valid email address")
        } else {
            emailError = nil
        }

        passwordError = password.isEmpty ? "Password is required" : nil

        if emailError != nil { return .email }
        if passwordError != nil { return .password }
        return nil
    }

    func login() async {
        guard !isLoading else { return }
        authError = nil
        guard validate() == nil else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            let admin = try await authService.signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            onSuccess(admin)
        } catch {
            authError = (error as? LocalizedError)?.errorDescription
                ?? L("Something went wrong. Please try again.")
        }
    }

    private static func isValidEmail(_ value: String) -> Bool {
        guard !value.contains(" ") else { return false }
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }
}
