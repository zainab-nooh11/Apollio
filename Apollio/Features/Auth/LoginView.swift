//
//  LoginView.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import SwiftUI

/// Player login form (Figma: Login).
/// Stage 1: UI only. Validation and sign-in move to LoginViewModel in Stage 2.
struct LoginView: View {
    var onSignUp: () -> Void = {}
    var onForgotPassword: () -> Void = {}   // Stage 3
    var onAdminLogin: () -> Void = {}       // Stage 5

    @State private var email = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.large) {
                ScreenHeader(title: "Login to your account")

                AppCard {
                    VStack(spacing: AppSpacing.large) {
                        AppTextField(title: "Email address", placeholder: "Enter email address",
                                     text: $email, keyboard: .emailAddress)
                            .textContentType(.username)
                            .submitLabel(.next)

                        AppTextField(title: "Password", placeholder: "Enter password",
                                     text: $password, isSecure: true)
                            .textContentType(.password)
                            .submitLabel(.go)
                    }
                }

                VStack(spacing: AppSpacing.small) {
                    AppLinkButton(title: "Forgot Password?", action: onForgotPassword)
                        .frame(maxWidth: .infinity, alignment: .trailing)

                    PrimaryButton(title: "Login") {
                        // Stage 2: call LoginViewModel.login()
                    }

                    AppLinkButton(prefix: "Don’t have an account?", title: "Sign Up", action: onSignUp)

                    AppLinkButton(title: "Login as Administrator", action: onAdminLogin)
                }
                .padding(.top, AppSpacing.large)
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .appScreenBackground()
        .appNavigationBar("Login")
    }
}

#Preview("Light") { NavigationStack { LoginView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { LoginView() }.preferredColorScheme(.dark) }
