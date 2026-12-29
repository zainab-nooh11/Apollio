//
//  ForgotPasswordView.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import SwiftUI

/// Request a password reset link (Figma: ForgotPassword, ForgotPassword-Error).
/// Reusable: the admin flow can show it too and decide where `onEmailSent` goes.
struct ForgotPasswordView: View {
    @State private var viewModel: ForgotPasswordViewModel
    @State private var isEmailFocused = false

    /// - Parameters:
    ///   - email: Pre-filled address (e.g. from the Login screen).
    ///   - sendReset: Sends the reset email (players: SessionManager.sendPasswordReset).
    ///   - onEmailSent: Called with the address after the link is sent.
    init(email: String = "",
         sendReset: @escaping (String) async throws -> Void,
         onEmailSent: @escaping (String) -> Void = { _ in }) {
        _viewModel = State(initialValue: ForgotPasswordViewModel(email: email, sendReset: sendReset, onSent: onEmailSent))
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(spacing: AppSpacing.large) {
                ScreenHeader(title: L("Reset your password"),
                             subtitle: L("Enter your email and we'll send a secure reset link."))

                AppCard {
                    AppTextField(title: L("Email address"), placeholder: L("Enter email address"),
                                 text: $viewModel.email, errorMessage: viewModel.emailError,
                                 keyboard: .emailAddress, isFocused: $isEmailFocused)
                        .textContentType(.username)
                        .submitLabel(.send)
                        .onSubmit(submit)
                }

                if let sendError = viewModel.sendError {
                    ErrorBanner(message: sendError)
                        .transition(.opacity)
                }

                PrimaryButton(title: L("Send reset link"), action: submit)
            }
            .animation(.easeOut(duration: 0.2), value: viewModel.sendError)
        }
        .appScreenBackground()
        .appNavigationBar(L("Forgot Password"))
        .loadingOverlay(viewModel.isLoading, message: L("Sending reset link…"))
        .onAppear {
            // Ready to type straight away, unless the email was already filled in.
            if viewModel.email.isEmpty { isEmailFocused = true }
        }
    }

    /// Hides the keyboard, then sends. If the email is invalid, the cursor moves back to it.
    private func submit() {
        isEmailFocused = false
        Task { isEmailFocused = !(await viewModel.sendResetLink()) }
    }
}

#Preview("Light") { NavigationStack { ForgotPasswordView(sendReset: { _ in }) }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { ForgotPasswordView(email: "alex@gmail.com", sendReset: { _ in }) }.preferredColorScheme(.dark) }
