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

    /// - Parameter initialAdmin: An admin who is already signed in (restored session). Skips the login screen.
    init(authService: any AdminAuthService, initialAdmin: AdminUser? = nil) {
        self.authService = authService
        self.admin = initialAdmin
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

    // statsService / contentService: leave them out to use Firestore (when Firebase is on) or the demo data.
    init(
        authService: any AdminAuthService = MockAdminAuthService(),
        statsService: (any AdminStatsService)? = nil,
        contentService: (any AdminContentService)? = nil,
        settingsService: (any AdminSettingsService)? = nil,
        initialAdmin: AdminUser? = nil,
        onLoginAsPlayer: @escaping () -> Void = {}
    ) {
        _session = State(initialValue: AdminSession(authService: authService, initialAdmin: initialAdmin))
        self.statsService = statsService ?? AdminServiceFactory.stats()
        self.contentService = contentService ?? AdminServiceFactory.content()
        self.settingsService = settingsService ?? AdminSettingsServiceFactory.make()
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
                // Alerts the admin about new reports while logged in (when Settings → New reports is on).
                .task(id: admin.id) { await NewReportNotifier.shared.run(service: contentService) }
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
        .task { await WordFilterStore.shared.load(from: settingsService) }   // the bad words list for the word filter
    }
}

#Preview {
    AdminFlowView()
}
