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

    init(viewModel: ChangePasswordViewModel, onForgotPassword: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: viewModel)
        self.onForgotPassword = onForgotPassword
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: "SHARED", title: "Choose a new password")

                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(
                            title: "Current password",
                            placeholder: "Enter current password",
                            text: $viewModel.currentPassword,
                            isSecure: true,
                            errorMessage: viewModel.currentError
                        )
                        .focused($focusedField, equals: .current)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .new }
                        .onChange(of: viewModel.currentPassword) { viewModel.currentError = nil }

                        AppTextField(
                            title: "New password",
                            placeholder: "Enter new password",
                            text: $viewModel.newPassword,
                            isSecure: true,
                            errorMessage: viewModel.newError
                        )
                        .focused($focusedField, equals: .new)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .confirm }
                        .onChange(of: viewModel.newPassword) { viewModel.newError = nil }

                        AppTextField(
                            title: "Confirm new password",
                            placeholder: "Re-enter new password",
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
                PrimaryButton(title: "Update password", isLoading: viewModel.isLoading, action: submit)
                SecondaryButton(title: "Forgot password?", action: onForgotPassword)
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar("Change Password")
        .alert("Password updated", isPresented: $viewModel.didSucceed) {
            Button("OK") { dismiss() }
        } message: {
            Text("Use your new password the next time you log in.")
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
