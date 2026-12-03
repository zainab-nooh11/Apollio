//
//  SignUpView.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import SwiftUI

/// Player registration form (Figma: SignUp, SignUp-RequiredFieldErrors, -WeakPassword, -PasswordMismatch).
struct SignUpView: View {
    private let onLogin: () -> Void

    @State private var viewModel: SignUpViewModel
    /// Which field has the cursor. Passed to each AppTextField through `focus(_:)`.
    @State private var focusedField: SignUpViewModel.Field?

    init(session: SessionManager,
         onLogin: @escaping () -> Void = {},
         onSignUpSuccess: @escaping () -> Void = {}) {   // Stage 5: go to MainTabView
        self.onLogin = onLogin
        _viewModel = State(initialValue: SignUpViewModel(session: session, onSuccess: onSignUpSuccess))
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(spacing: AppSpacing.large) {
                ScreenHeader(title: "Create your account", subtitle: viewModel.subtitle)
                    .contentTransition(.opacity)

                formCard

                if let authError = viewModel.authError {
                    ErrorBanner(message: authError)
                        .transition(.opacity)
                }

                VStack(spacing: AppSpacing.small) {
                    PrimaryButton(title: "Create account", action: submit)

                    AppLinkButton(prefix: "Already have an account?", title: "Login", action: onLogin)
                }
            }
            .animation(.easeOut(duration: 0.2), value: viewModel.subtitle)
            .animation(.easeOut(duration: 0.2), value: viewModel.authError)
        }
        .appScreenBackground()
        .appNavigationBar("Sign Up")
        .loadingOverlay(viewModel.isLoading, message: "Creating your account…")
    }

    private var formCard: some View {
        AppCard {
            VStack(spacing: AppSpacing.medium) {
                AppTextField(title: "Full name", placeholder: "Enter full name",
                             text: $viewModel.fullName, errorMessage: viewModel.fullNameError,
                             autocapitalization: .words, isFocused: focus(.fullName))
                    .textContentType(.name)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .email }

                AppTextField(title: "Email address", placeholder: "Enter your email address",
                             text: $viewModel.email, errorMessage: viewModel.emailError,
                             keyboard: .emailAddress, isFocused: focus(.email))
                    // Not .username / .newPassword on this form: without an associated
                    // domain, iOS's "Strong Password" AutoFill still opens and corrupts
                    // typing (on iPad it copies the first key into Confirm and drops the
                    // rest). Plain email + no content type on the passwords avoids it.
                    // Revisit when Firebase + associated domains are set up.
                    .textContentType(.emailAddress)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }

                AppTextField(title: "Password", placeholder: "Enter your password",
                             text: $viewModel.password, isSecure: true,
                             errorMessage: viewModel.passwordError, isFocused: focus(.password))
                    .textContentType(nil)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .confirmPassword }

                AppTextField(title: "Confirm password", placeholder: "Re-enter your password",
                             text: $viewModel.confirmPassword, isSecure: true,
                             errorMessage: viewModel.confirmPasswordError,
                             isFocused: focus(.confirmPassword))
                    .textContentType(nil)
                    .submitLabel(.join)
                    .onSubmit(submit)
            }
        }
    }

    /// True while `field` has the cursor; setting it moves the cursor.
    private func focus(_ field: SignUpViewModel.Field) -> Binding<Bool> {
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

    /// Hides the keyboard, then signs up. If a field is invalid, the cursor moves to it.
    private func submit() {
        focusedField = nil
        Task { focusedField = await viewModel.signUp() }
    }
}

#Preview("Light") { NavigationStack { SignUpView(session: .preview) }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { SignUpView(session: .preview) }.preferredColorScheme(.dark) }
