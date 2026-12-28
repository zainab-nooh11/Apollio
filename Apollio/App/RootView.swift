//
//  RootView.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/11/2026.
//

import SwiftUI

/// Decides which flow the app shows:
/// Splash (restoring the session) → player auth / admin flow → main tabs.
/// Signing in or out through SessionManager switches screens automatically.
/// Only a signed-in player opens the main tabs; admins stay in the admin flow.
struct RootView: View {
    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services

    @State private var hasFinishedLaunch = false
    @State private var showsAdminFlow = false
    /// After "Login as Player" on the admin screen, open the player Login directly.
    @State private var playerStartsAtLogin = false
    @State private var supportRequest: SupportRequest?

    /// Keeps the splash up briefly so the branding doesn't just flash past.
    private let minimumSplashDuration: Duration = .seconds(1)

    private enum Screen: Equatable {
        case splash, playerAuth, admin, main
    }

    private var screen: Screen {
        if !hasFinishedLaunch { return .splash }
        if session.isPlayerSignedIn { return .main }
        return showsAdminFlow ? .admin : .playerAuth
    }

    // ZStack (not Group): modifiers below must attach once to the container,
    // not to each screen, so the launch task runs only once.
    var body: some View {
        ZStack {
            switch screen {
            case .splash:
                // Fades out a little faster than Welcome fades in, so the two
                // logos (at different heights) barely overlap.
                SplashView()
                    .transition(.opacity.animation(.easeOut(duration: 0.25)))
            case .playerAuth:
                WelcomeView(initialPath: playerStartsAtLogin ? [.login] : [],
                            onAdminLogin: { showsAdminFlow = true })
            case .admin:
                // Zahra's admin flow manages its own screens and navigation.
                // Its login uses the shared SessionManager (admin role required).
                AdminFlowView(authService: SessionAdminAuthService(session: session),
                              onLoginAsPlayer: {
                    playerStartsAtLogin = true
                    showsAdminFlow = false
                })
            case .main:
                // New for every sign-in, so no screen or data is left from the previous account.
                MainTabView().id(session.sessionID)
            }
        }
        // Cross-fade whenever the flow changes (splash, auth, admin, main tabs).
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.35), value: screen)
        .task { await finishLaunch() }
        // While an admin is signed in: players they suspend or remove leave the Rankings, and
        // return when reactivated.
        .task(id: session.currentUser?.role) {
            guard session.currentUser?.role == .admin else { return }
            await services.progress.syncRankingsWithAccountStatus()
        }
        // An admin suspended or removed the account: SessionManager has already signed out.
        .alert(forcedSignOutTitle, isPresented: showsForcedSignOut) {
            Button("Contact Support") {
                if let error = session.forcedSignOut {
                    supportRequest = .appeal(for: error, accountEmail: session.forcedSignOutEmail)
                }
                session.dismissForcedSignOut()
            }
            Button("OK", role: .cancel) { session.dismissForcedSignOut() }
        } message: {
            Text(session.forcedSignOut?.errorDescription ?? "")
        }
        .contactSupport($supportRequest)
        .onChange(of: session.isPlayerSignedIn) { _, isSignedIn in
            // After signing out, start again from the Welcome screen.
            if isSignedIn { playerStartsAtLogin = false }
        }
    }

    private var forcedSignOutTitle: String {
        if case .accountRemoved = session.forcedSignOut { return "Account Removed" }
        return "Account Suspended"
    }

    /// Waits for the splash, so the message isn't lost behind the launch animation.
    private var showsForcedSignOut: Binding<Bool> {
        Binding(get: { hasFinishedLaunch && session.forcedSignOut != nil },
                set: { if !$0 { session.dismissForcedSignOut() } })
    }

    /// Restores the previous session, keeping the splash up for at least `minimumSplashDuration`.
    private func finishLaunch() async {
        let start = ContinuousClock.now
        await session.restoreSession()
        let remaining = minimumSplashDuration - (ContinuousClock.now - start)
        if remaining > .zero { try? await Task.sleep(for: remaining) }
        hasFinishedLaunch = true
    }
}

#Preview {
    RootView()
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
        .environment(ToastCenter())
        .appToastHost()
        .appAppearance()
}
