//
//  ApollioApp.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/11/2026.
//

import SwiftUI

@main
struct ApollioApp: App {
    /// Shared sign-in state for the whole app.
    /// Swap MockAuthService for FirebaseAuthService once Firebase is configured.
    @State private var session = SessionManager(authService: MockAuthService())
    /// App-wide toasts, shown above every screen (see AppToast.swift).
    @State private var toastCenter = ToastCenter()

    init() {
        FirebaseSetup.configure()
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
