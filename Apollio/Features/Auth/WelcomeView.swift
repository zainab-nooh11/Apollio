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
}

/// First screen for signed-out users (Figma: WelcomeScreen).
/// Owns the auth NavigationStack so Login and Sign Up get the native glass back button.
struct WelcomeView: View {
    @State private var path: [AuthRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { proxy in
                ScrollView {
                    content
                        .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .appScreenBackground()
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .login:
                    // Replace (not push) so Back always returns to Welcome.
                    LoginView(onSignUp: { path = [.signUp] })
                case .signUp:
                    SignUpView(onLogin: { path = [.login] })
                }
            }
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Spacer(minLength: AppSpacing.extraLarge)

            // Logo and app name
            VStack(spacing: AppSpacing.small) {
                Image(.appLogo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 23))
                    .accessibilityHidden(true)

                Text("Apollio")
                    .font(.title.bold())
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)
            }

            Text("Test your knowledge, challenge others, and climb the leaderboard!")
                .font(.title.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .multilineTextAlignment(.center)
                .padding(.top, 60)

            Spacer(minLength: AppSpacing.extraLarge)

            // Actions
            VStack(spacing: AppSpacing.medium) {
                Text("Login to continue or create an account to get started")
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, AppSpacing.small)

                PrimaryButton(title: "Login") { path.append(.login) }
                SecondaryButton(title: "Create an account") { path.append(.signUp) }
            }
            .padding(.bottom, AppSpacing.extraLarge)
        }
        .padding(.horizontal, AppSpacing.large)
        .readableContentWidth()
    }
}

#Preview("Light") { WelcomeView().preferredColorScheme(.light) }
#Preview("Dark") { WelcomeView().preferredColorScheme(.dark) }
