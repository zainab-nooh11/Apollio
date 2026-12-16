//
//  AdminFlowView.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import SwiftUI
import Observation

@Observable
@MainActor
final class AdminSession {
    private(set) var admin: AdminUser?
    let authService: any AdminAuthService

    init(authService: any AdminAuthService) {
        self.authService = authService
    }

    func signIn(_ admin: AdminUser) {
        self.admin = admin
    }

    func signOut() {
        try? authService.signOut()
        admin = nil
    }

    /// Used after the account was deleted: nothing to sign out of, just go back to the login screen.
    func endSession() {
        admin = nil
    }
}

struct AdminFlowView: View {
    @State private var session: AdminSession
    private let statsService: any AdminStatsService
    private let contentService: any AdminContentService
    private let settingsService: any AdminSettingsService
    private let onLoginAsPlayer: () -> Void

    // Swap the defaults for FirebaseAdminAuthService() (and a Firestore-backed
    // stats service) once Firebase is configured in the app.
    init(
        authService: any AdminAuthService = MockAdminAuthService(),
        statsService: any AdminStatsService = MockAdminStatsService(),
        contentService: any AdminContentService = MockAdminContentService(),
        settingsService: any AdminSettingsService = MockAdminSettingsService(),
        onLoginAsPlayer: @escaping () -> Void = {}
    ) {
        _session = State(initialValue: AdminSession(authService: authService))
        self.statsService = statsService
        self.contentService = contentService
        self.settingsService = settingsService
        self.onLoginAsPlayer = onLoginAsPlayer
    }

    var body: some View {
        Group {
            if let admin = session.admin {
                AdminDashboardView(
                    viewModel: AdminDashboardViewModel(admin: admin, statsService: statsService),
                    authService: session.authService,
                    contentService: contentService,
                    settingsService: settingsService,
                    onSignOut: { session.signOut() },
                    onAccountDeleted: { session.endSession() }
                )
                .id(admin.id)
            } else {
                AdminLoginView(
                    viewModel: AdminLoginViewModel(
                        authService: session.authService,
                        onSuccess: { session.signIn($0) }
                    ),
                    sendPasswordReset: { try await session.authService.sendPasswordReset(email: $0) },
                    onLoginAsPlayer: onLoginAsPlayer
                )
            }
        }
        .animation(.default, value: session.admin)
        .appAppearance()   // language, theme and text size from Settings
    }
}

//to login everythime: admin@apollio.com
//password to login: Admin123!

#Preview {
    AdminFlowView()
}
