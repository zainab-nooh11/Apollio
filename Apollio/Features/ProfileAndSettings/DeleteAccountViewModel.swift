//
//  DeleteAccountViewModel.swift
//  Apollio
//
//  Created by Zahra on 03/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class DeleteAccountViewModel {
    var password = ""
    var passwordError: String?
    private(set) var authError: String?
    private(set) var isLoading = false

    private let authService: any AdminAuthService
    private let onDeleted: () -> Void

    init(authService: any AdminAuthService, onDeleted: @escaping () -> Void) {
        self.authService = authService
        self.onDeleted = onDeleted
    }

    @discardableResult
    func validate() -> Bool {
        passwordError = password.isEmpty ? L("Enter your password to continue") : nil
        return passwordError == nil
    }

    func deleteAccount() async {
        guard !isLoading else { return }
        authError = nil
        guard validate() else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            try await authService.deleteAccount(password: password)
            onDeleted()
        } catch AdminAuthError.wrongPassword {
            passwordError = L("That password is incorrect")
        } catch {
            authError = (error as? LocalizedError)?.errorDescription
                ?? L("Something went wrong. Please try again.")
        }
    }
}
