//
//  PlayerSettingsScreen.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

struct PlayerSettingsScreen: View {
    @Environment(SessionManager.self) private var session

    var body: some View {
        let account = PlayerAccountService(session: session)
        let email = session.currentUser?.email ?? ""

        PlayerSettingsView(
            email: email,
            onLogOut: { try? session.signOut() },
            // The SAME screens the admin side uses:
            changePassword: {
                ChangePasswordView(viewModel: ChangePasswordViewModel(authService: account), eyebrow: nil)
            },
            reportProblem: {
                ReportProblemView(
                    viewModel: ReportProblemViewModel(fromEmail: email, service: DemoProblemReportService()),
                    eyebrow: nil
                )
            },
            deleteAccount: {
                // After deleting, SessionManager signs the user out and RootView goes to Welcome by itself.
                DeleteAccountView(viewModel: DeleteAccountViewModel(authService: account, onDeleted: {}))
            }
        )
    }
}

/// Pretends to send the message. Replace with the real service (Firebase) later.
private struct DemoProblemReportService: ProblemReportService {
    func sendProblemReport(from email: String, message: String, attachments: [Data]) async throws {
        try await Task.sleep(for: .milliseconds(500))
    }
}

#Preview {
    NavigationStack {
        PlayerSettingsScreen()
    }
    .environment(SessionManager.preview)
}
