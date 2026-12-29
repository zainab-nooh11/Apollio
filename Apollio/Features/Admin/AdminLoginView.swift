//
//  AdminLoginView.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import SwiftUI

struct AdminLoginView: View {
    @State private var viewModel: AdminLoginViewModel
    @State private var isShowingForgotPassword = false
    @FocusState private var focusedField: AdminLoginViewModel.Field?

    private let sendPasswordReset: (String) async throws -> Void
    private let onLoginAsPlayer: () -> Void

    init(
        viewModel: AdminLoginViewModel,
        sendPasswordReset: @escaping (String) async throws -> Void = { _ in },
        onLoginAsPlayer: @escaping () -> Void = {}
    ) {
        _viewModel = State(initialValue: viewModel)
        self.sendPasswordReset = sendPasswordReset
        self.onLoginAsPlayer = onLoginAsPlayer
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.medium) {
                    ScreenHeader(title: L("Administrator Login"), subtitle: L("Continue your Apollio journey."))

                    AppCard {
                        VStack(spacing: AppSpacing.medium) {
                            AppTextField(
                                title: L("Email address"),
                                placeholder: L("Enter email address"),
                                text: $viewModel.email,
                                errorMessage: viewModel.emailError,
                                keyboard: .emailAddress
                            )
                            .focused($focusedField, equals: .email)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .password }
                            .onChange(of: viewModel.email) { viewModel.emailError = nil }

                            AppTextField(
                                title: L("Password"),
                                placeholder: L("Enter password"),
                                text: $viewModel.password,
                                isSecure: true,
                                errorMessage: viewModel.passwordError
                            )
                            .focused($focusedField, equals: .password)
                            .submitLabel(.go)
                            .onSubmit(submit)
                            .onChange(of: viewModel.password) { viewModel.passwordError = nil }
                        }
                    }

                    if let authError = viewModel.authError {
                        ErrorBanner(message: authError)
                    }

                    AppLinkButton(title: L("Forgot Password?")) { isShowingForgotPassword = true }
                        .frame(maxWidth: .infinity, alignment: .trailing)

                    PrimaryButton(title: L("Login"), isLoading: viewModel.isLoading, action: submit)
                        .padding(.top, AppSpacing.medium)

                    AppLinkButton(title: L("Login as Player"), action: onLoginAsPlayer)
                }
                .padding(AppSpacing.medium)
                .readableContentWidth()
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .appScreenBackground()
            .appNavigationBar(L("Login"))
            .navigationDestination(isPresented: $isShowingForgotPassword) {
                            // The email typed on the login screen is pre-filled.
                            AdminForgotPasswordView(email: viewModel.email, sendReset: sendPasswordReset)
                        }
        }
    }

    private func submit() {
        if let invalid = viewModel.validate() {
            focusedField = invalid
            return
        }
        focusedField = nil
        Task { await viewModel.login() }
    }
}

#Preview("Login") {
    AdminLoginView(viewModel: .init(authService: MockAdminAuthService(), onSuccess: { _ in }))
}

#Preview("Login – Dark") {
    AdminLoginView(viewModel: .init(authService: MockAdminAuthService(), onSuccess: { _ in }))
        .preferredColorScheme(.dark)
}
