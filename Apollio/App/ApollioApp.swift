//
//  ApollioApp.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/11/2026.
//

import SwiftUI

@main
struct ApollioApp: App {
    /// Shared sign-in state for the whole app (players and admins).
    @State private var session: SessionManager
    /// App-wide toasts, shown above every screen (see AppToast.swift).
    @State private var toastCenter = ToastCenter()

    init() {
        FirebaseSetup.configure()
        // Firebase when GoogleService-Info.plist is present, otherwise the demo accounts.
        let authService: any AuthService = FirebaseSetup.isConfigured ? FirebaseAuthService() : MockAuthService()
        _session = State(initialValue: SessionManager(authService: authService))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .appToastHost()
                .environment(session)
                .environment(toastCenter)
        }
    }
}
