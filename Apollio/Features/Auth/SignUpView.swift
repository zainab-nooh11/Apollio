//
//  SignUpView.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import SwiftUI

/// Player registration form (Figma: SignUp).
/// Stage 1: UI only. Validation and account creation move to SignUpViewModel in Stage 2.
struct SignUpView: View {
    var onLogin: () -> Void = {}

    @State private var fullName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.large) {
                ScreenHeader(title: "Create your account",
                             subtitle: "Sign up to start learning and challenging.")

                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(title: "Full name", placeholder: "Enter full name",
                                     text: $fullName, autocapitalization: .words)
                            .textContentType(.name)

                        AppTextField(title: "Email address", placeholder: "Enter your email address",
                                     text: $email, keyboard: .emailAddress)
                            .textContentType(.emailAddress)

                        AppTextField(title: "Password", placeholder: "Enter your password",
                                     text: $password, isSecure: true)
                            .textContentType(.newPassword)

                        AppTextField(title: "Confirm password", placeholder: "Enter your confirmed password",
                                     text: $confirmPassword, isSecure: true)
                            .textContentType(.newPassword)
                    }
                    .submitLabel(.next)
                }

                VStack(spacing: AppSpacing.small) {
                    PrimaryButton(title: "Create account") {
                        // Stage 2: call SignUpViewModel.signUp()
                    }

                    AppLinkButton(prefix: "Already have an account?", title: "Login", action: onLogin)
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .appScreenBackground()
        .appNavigationBar("Sign Up")
    }
}

#Preview("Light") { NavigationStack { SignUpView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { SignUpView() }.preferredColorScheme(.dark) }
