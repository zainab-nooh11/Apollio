//
//  LoginView.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import SwiftUI

/// Player login form (Figma: Login, Login-EmptyFields, Login-InvalidCredentials, Login-Loading).
struct LoginView: View {
    private let onSignUp: () -> Void
    /// Receives the email typed so far, so Forgot Password can pre-fill it.
    private let onForgotPassword: (String) -> Void
    private let onAdminLogin: () -> Void       // Stage 5

    @State private var viewModel: LoginViewModel
    /// Which field has the cursor. Passed to each AppTextField through `focus(_:)`.
    @State private var focusedField: LoginViewModel.Field?

    init(session: SessionManager,
         onSignUp: @escaping () -> Void = {},
         onForgotPassword: @escaping (String) -> Void = { _ in },
         onAdminLogin: @escaping () -> Void = {},
         onLoginSuccess: @escaping () -> Void = {}) {   // Stage 5: go to MainTabView
        self.onSignUp = onSignUp
        self.onForgotPassword = onForgotPassword
        self.onAdminLogin = onAdminLogin
        _viewModel = State(initialValue: LoginViewModel(session: session, onSuccess: onLoginSuccess))
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(spacing: AppSpacing.large) {
                ScreenHeader(title: "Login to your account")

                VStack(spacing: AppSpacing.small) {
                    formCard

                    AppLinkButton(title: "Forgot Password?") {
                        focusedField = nil
                        onForgotPassword(InputValidator.trimmed(viewModel.email))
                    }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                if let authError = viewModel.authError {
                    ErrorBanner(message: authError)
                        .transition(.opacity)
                }

                VStack(spacing: AppSpacing.small) {
                    PrimaryButton(title: "Login", action: submit)

                    AppLinkButton(prefix: "Don’t have an account?", title: "Sign Up", action: onSignUp)
                }

                AppLinkButton(title: "Login as Administrator", action: onAdminLogin)
            }
            .animation(.easeOut(duration: 0.2), value: viewModel.authError)
        }
        .appScreenBackground()
        .appNavigationBar("Login")
        .loadingOverlay(viewModel.isLoading, message: "Checking your details…")
    }

    private var formCard: some View {
        AppCard {
            VStack(spacing: AppSpacing.medium) {
                AppTextField(title: "Email address", placeholder: "Enter email address",
                             text: $viewModel.email, errorMessage: viewModel.emailError,
                             isInvalid: viewModel.highlightsFields, keyboard: .emailAddress,
                             isFocused: focus(.email))
                    .textContentType(.username)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }

                AppTextField(title: "Password", placeholder: "Enter password",
                             text: $viewModel.password, isSecure: true,
                             errorMessage: viewModel.passwordError,
                             isInvalid: viewModel.highlightsFields,
                             isFocused: focus(.password))
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit(submit)
            }
        }
    }

    /// True while `field` has the cursor; setting it moves the cursor.
    private func focus(_ field: LoginViewModel.Field) -> Binding<Bool> {
        Binding(
            get: { focusedField == field },
            set: { isFocused in
                if isFocused {
                    focusedField = field
                } else if focusedField == field {
                    focusedField = nil
                }
            }
        )
    }

    /// Hides the keyboard, then logs in. If a field is invalid, the cursor moves to it.
    private func submit() {
        focusedField = nil
        Task { focusedField = await viewModel.login() }
    }
}

#Preview("Light") { NavigationStack { LoginView(session: .preview) }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { LoginView(session: .preview) }.preferredColorScheme(.dark) }
