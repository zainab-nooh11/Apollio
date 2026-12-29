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
                    authForm(mode: .login)
                case .signUp:
                    authForm(mode: .signUp)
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

    /// Login and Sign Up share one screen; its links switch between them in place,
    /// so Back always returns to Welcome.
    /// Login success needs no callback: RootView switches to the main tabs
    /// as soon as SessionManager has a signed-in user.
    private func authForm(mode: AuthFormView.Mode) -> some View {
        AuthFormView(mode: mode,
                     session: session,
                     onForgotPassword: { email in path.append(.forgotPassword(email: email)) },
                     onAdminLogin: onAdminLogin,
                     onSignUpSuccess: {
                         // Hosted at the app root, so it stays visible while
                         // RootView swaps this flow for the main tabs.
                         toastCenter?.show("Account created successfully!")
                     })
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
                Text(L("Login to continue or create an account to get started"))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, AppSpacing.small)

                PrimaryButton(title: L("Login")) { path.append(.login) }
                SecondaryButton(title: L("Create an account")) { path.append(.signUp) }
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
                    // Same size and corners as the splash logo (LaunchLogo, 80 pt).
                    .frame(width: 80, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .appCardShadow()
                    .accessibilityHidden(true)

                Text(L("Apollio"))
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)
            }

            Text(L("Test your knowledge, challenge others, and climb the leaderboard!"))
                .font(.title2.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview("Light") { WelcomeView().environment(SessionManager.preview).preferredColorScheme(.light) }
#Preview("Dark") { WelcomeView().environment(SessionManager.preview).preferredColorScheme(.dark) }
