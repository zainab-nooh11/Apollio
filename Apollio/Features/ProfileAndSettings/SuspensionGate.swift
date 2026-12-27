//
//  SuspensionGate.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//
//  Suspended players can't play or create quizzes until an admin unsuspends them.
//  Wrap the player's PLAY screen and CREATE QUIZ screen in this gate:
//
//      SuspensionGate(userID: session.currentUser?.id ?? "", feature: .play, service: noticeService) {
//          PlayHomeView()            // the real Play screen
//      }
//
//      SuspensionGate(userID: session.currentUser?.id ?? "", feature: .createQuizzes, service: noticeService) {
//          CreateQuizHomeView()      // the real Create Quiz screen
//      }
//
//  The gate asks the service every time the screen appears, and when the app comes back to the
//  front, so a player who was suspended while the app was open is stopped.
//

import SwiftUI

/// What the gate protects.
enum SuspensionFeature {
    case play, createQuizzes

    var phrase: String {
        switch self {
        case .play:          "play challenges"
        case .createQuizzes: "create quizzes"
        }
    }
}

struct SuspensionGate<Content: View>: View {
    let userID: String
    let feature: SuspensionFeature
    let service: any UserNoticeService
    /// Optional: lets the player open their messages from the blocked screen.
    let onOpenMessages: (() -> Void)?
    private let content: () -> Content

    @State private var status: AccountStatus = .active
    @Environment(\.scenePhase) private var scenePhase

    init(
        userID: String,
        feature: SuspensionFeature,
        service: any UserNoticeService,
        onOpenMessages: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.userID = userID
        self.feature = feature
        self.service = service
        self.onOpenMessages = onOpenMessages
        self.content = content
    }

    var body: some View {
        Group {
            if status == .active {
                content()
            } else {
                SuspendedAccountView(status: status, feature: feature, onOpenMessages: onOpenMessages)
            }
        }
        .task(id: userID) { await refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    private func refresh() async {
        guard !userID.isEmpty else { return }
        if let newStatus = try? await service.fetchAccountStatus(userID: userID) {
            status = newStatus
        }
    }
}

/// What a suspended (or removed) player sees instead of the Play / Create Quiz screen.
struct SuspendedAccountView: View {
    let status: AccountStatus
    let feature: SuspensionFeature
    let onOpenMessages: (() -> Void)?

    private var title: String {
        status == .removed ? "Your account was removed" : "Your account is suspended"
    }

    private var message: String {
        if status == .removed {
            return "An admin removed your account, so you can't \(feature.phrase) any more."
        }
        return "An admin suspended your account, so you can't \(feature.phrase) until it is unsuspended. You will get a message when it is."
    }

    var body: some View {
        VStack {
            if let onOpenMessages {
                EmptyStateView(
                    systemImage: "pause.circle",
                    title: title,
                    message: message,
                    actionTitle: "See my messages",
                    action: onOpenMessages
                )
            } else {
                EmptyStateView(systemImage: "pause.circle", title: title, message: message)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appScreenBackground()
    }
}

#Preview("Suspended") {
    SuspendedAccountView(status: .suspended, feature: .play, onOpenMessages: {})
}
