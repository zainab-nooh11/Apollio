//
//  PlayerNoticeFirestoreService.swift
//  Apollio
//
//  Created by Zahra on 30/12/2026.
//
//  Reads the warnings the admins sent to this player: users/{uid}/warnings/{id}.
//  The rules already allow the owner to read them and to change only "isRead".
//

import Foundation
import FirebaseFirestore

@MainActor
final class FirestoreUserNoticeService: UserNoticeService {
    private let db = Firestore.firestore()
    private let userID: String

    init(userID: String) {
        self.userID = userID
    }

    private var warnings: CollectionReference {
        db.collection("users").document(userID).collection("warnings")
    }

    /// Newest first.
    func fetchNotices(userID: String) async throws -> [UserNotice] {
        try await ServiceError.wrap {
            let snapshot = try await warnings.order(by: "createdAt", descending: true).getDocuments()
            return FirestoreCoding.decodeAll(UserWarning.self, from: snapshot).map { warning in
                UserNotice(
                    id: warning.id,
                    userID: userID,
                    userEmail: "",
                    kind: .warning,
                    channel: .inApp,
                    title: warning.title ?? "A warning from the admins",
                    message: warning.message,
                    date: warning.createdAt ?? Date(),
                    isRead: warning.isRead
                )
            }
        }
    }

    func markNoticeRead(id: String) async throws {
        _ = try await ServiceError.wrap {
            try await warnings.document(id).updateData(["isRead": true])
        }
    }

    func fetchAccountStatus(userID: String) async throws -> AccountStatus {
        try await ServiceError.wrap {
            let snapshot = try await db.collection("users").document(userID).getDocument()
            switch snapshot.data()?["status"] as? String {
            case "suspended": return .suspended
            case "removed":   return .removed
            default:          return .active
            }
        }
    }
}

enum PlayerNoticeServiceFactory {
    /// Real warnings from Firestore when Firebase is on, the demo messages otherwise.
    @MainActor
    static func make(userID: String) -> any UserNoticeService {
        FirebaseSetup.isConfigured ? FirestoreUserNoticeService(userID: userID) : MockAdminContentService.shared
    }
}
