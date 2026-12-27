//
//  UserNoticeModels.swift
//  Apollio
//
//  Created by Zahra on 22/12/2026.
//

import Foundation

nonisolated enum UserNoticeKind: Hashable, Sendable {
    case warning, suspended, unsuspended, accountRemoved
}

/// How the message reaches the player: inside the app, or by email (an account that was removed
/// can't open the app any more).
nonisolated enum NoticeChannel: Hashable, Sendable {
    case inApp, email
}

/// What a player is allowed to do. Only `.active` players can play and create quizzes.
nonisolated enum AccountStatus: Hashable, Sendable {
    case active, suspended, removed
}

struct UserNotice: Identifiable, Hashable, Sendable {
    let id: String
    var userID: String
    var userEmail: String
    var kind: UserNoticeKind
    var channel: NoticeChannel
    var title: String
    var message: String
    var date: Date
    var isRead: Bool
}

/// The words of each message. The admin's reason (if they wrote one) is added at the end.
nonisolated enum NoticeText {
    static func warning(_ adminMessage: String) -> (title: String, message: String) {
        ("A warning from the admins", adminMessage)
    }

    static func suspended(reason: String?) -> (title: String, message: String) {
        (
            "Your account was suspended",
            "An admin suspended your account. Until it is unsuspended, you can't play challenges or create quizzes. You will get a message here when your account is active again."
                + reasonSentence(reason)
        )
    }

    static func unsuspended() -> (title: String, message: String) {
        (
            "Your account is active again",
            "An admin unsuspended your account. You can play challenges and create quizzes again."
        )
    }

    static func accountRemoved(reason: String?) -> (title: String, message: String) {
        (
            "Your account was removed",
            "An admin removed your Apollio account, so you can't log in any more."
                + reasonSentence(reason)
        )
    }

    private static func reasonSentence(_ reason: String?) -> String {
        guard let reason = reason?.trimmingCharacters(in: .whitespacesAndNewlines), !reason.isEmpty else { return "" }
        return " Reason: \(reason)"
    }
}
