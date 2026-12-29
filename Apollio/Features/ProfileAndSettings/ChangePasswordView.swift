//
//  ChangePasswordView.swift
//  Apollio
//
//  Created by Zahra on 03/12/2026.
//

import SwiftUI

struct ChangePasswordView: View {
    @State private var viewModel: ChangePasswordViewModel
    @FocusState private var focusedField: ChangePasswordViewModel.Field?
    @Environment(\.dismiss) private var dismiss

    private let onForgotPassword: () -> Void
    /// Shown on the admin side; the player side passes nil.
    private let eyebrow: String?

    init(viewModel: ChangePasswordViewModel, eyebrow: String? = "SHARED", onForgotPassword: @escaping () -> Void = {}) {
        self.eyebrow = eyebrow
        _viewModel = State(initialValue: viewModel)
        self.onForgotPassword = onForgotPassword
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: eyebrow.map(L), title: L("Choose a new password"))

                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(
                            title: L("Current password"),
                            placeholder: L("Enter current password"),
                            text: $viewModel.currentPassword,
                            isSecure: true,
                            errorMessage: viewModel.currentError
                        )
                        .focused($focusedField, equals: .current)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .new }
                        .onChange(of: viewModel.currentPassword) { viewModel.currentError = nil }

                        AppTextField(
                            title: L("New password"),
                            placeholder: L("Enter new password"),
                            text: $viewModel.newPassword,
                            isSecure: true,
                            errorMessage: viewModel.newError
                        )
                        .focused($focusedField, equals: .new)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .confirm }
                        .onChange(of: viewModel.newPassword) { viewModel.newError = nil }

                        AppTextField(
                            title: L("Confirm new password"),
                            placeholder: L("Re-enter new password"),
                            text: $viewModel.confirmPassword,
                            isSecure: true,
                            errorMessage: viewModel.confirmError
                        )
                        .focused($focusedField, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        .onChange(of: viewModel.confirmPassword) { viewModel.confirmError = nil }
                    }
                }

                if let authError = viewModel.authError {
                    ErrorBanner(message: authError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.small) {
                PrimaryButton(title: L("Update password"), isLoading: viewModel.isLoading, action: submit)
                SecondaryButton(title: L("Forgot password?"), action: onForgotPassword)
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Change Password"))
        .alert(L("Password updated"), isPresented: $viewModel.didSucceed) {
            Button(L("OK")) { dismiss() }
        } message: {
            Text(L("Use your new password the next time you log in."))
        }
    }

    private func submit() {
        if let invalid = viewModel.validate() {
            focusedField = invalid
            return
        }
        focusedField = nil
        Task { await viewModel.submit() }
    }
}

#Preview("Change password") {
    NavigationStack {
        ChangePasswordView(viewModel: .init(authService: MockAdminAuthService()))
    }
}

#Preview("Change password – Dark") {
    NavigationStack {
        ChangePasswordView(viewModel: .init(authService: MockAdminAuthService()))
    }
    .preferredColorScheme(.dark)
}
