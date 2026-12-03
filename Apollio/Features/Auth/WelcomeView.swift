//
//  WelcomeView.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import SwiftUI

/// Screens reachable from the Welcome screen.
enum AuthRoute: Hashable {
    case login, signUp
    case forgotPassword(email: String)
    case checkEmail(email: String)
}

/// First screen for signed-out users (Figma: WelcomeScreen).
/// Owns the auth NavigationStack so Login and Sign Up get the native glass back button.
struct WelcomeView: View {
    @Environment(SessionManager.self) private var session
    /// Optional, so previews without a ToastCenter still work.
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?
    @State private var path: [AuthRoute]
    private let onAdminLogin: () -> Void

    /// - Parameters:
    ///   - initialPath: Screens to open on top of Welcome, e.g. `[.login]` when
    ///     returning from the admin login.
    ///   - onAdminLogin: "Login as Administrator" on the Login screen (RootView shows the admin flow).
    init(initialPath: [AuthRoute] = [], onAdminLogin: @escaping () -> Void = {}) {
        _path = State(initialValue: initialPath)
        self.onAdminLogin = onAdminLogin
    }

    var body: some View {
        NavigationStack(path: $path) {
            AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth,
                               regularMaxHeight: AppLayout.maxRegularContentHeight) {
                content
            }
            .appScreenBackground()
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .login:
                    // Replace (not push) so Back always returns to Welcome.
                    LoginView(session: session,
                              onSignUp: { path = [.signUp] },
                              onForgotPassword: { email in path.append(.forgotPassword(email: email)) },
                              onAdminLogin: onAdminLogin)
                    // Success needs no callback: RootView switches to the main tabs
                    // as soon as SessionManager has a signed-in user.
                case .signUp:
                    SignUpView(session: session,
                               onLogin: { path = [.login] },
                               onSignUpSuccess: {
                                   // Hosted at the app root, so it stays visible while
                                   // RootView swaps this flow for the main tabs.
                                   toastCenter?.show("Account created successfully!")
                               })
                case .forgotPassword(let email):
                    ForgotPasswordView(email: email,
                                       sendReset: sendPasswordReset,
                                       onEmailSent: { sentTo in path.append(.checkEmail(email: sentTo)) })
                case .checkEmail(let email):
                    // Back to login drops Forgot Password and Check Email from the stack.
                    CheckEmailView(email: email,
                                   sendReset: sendPasswordReset,
                                   onBackToLogin: { path = [.login] })
                }
            }
        }
    }

    /// Player password reset through the shared session.
    private func sendPasswordReset(to email: String) async throws {
        try await session.sendPasswordReset(to: email)
    }

    private var content: some View {
        VStack(spacing: 0) {
            Spacer(minLength: AppSpacing.extraLarge)

            branding

            Spacer(minLength: AppSpacing.extraLarge)

            // Actions
            VStack(spacing: AppSpacing.small) {
                Text("Login to continue or create an account to get started")
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, AppSpacing.small)

                PrimaryButton(title: "Login") { path.append(.login) }
                SecondaryButton(title: "Create an account") { path.append(.signUp) }
            }
            .padding(.bottom, AppSpacing.medium)
        }
    }

    /// Logo, app name and tagline, grouped so they read as one block.
    private var branding: some View {
        VStack(spacing: AppSpacing.large) {
            VStack(spacing: AppSpacing.small) {
                Image(.appLogo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .appCardShadow()
                    .accessibilityHidden(true)

                Text("Apollio")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)
            }

            Text("Test your knowledge, challenge others, and climb the leaderboard!")
                .font(.title2.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview("Light") { WelcomeView().environment(SessionManager.preview).preferredColorScheme(.light) }
#Preview("Dark") { WelcomeView().environment(SessionManager.preview).preferredColorScheme(.dark) }
