//
//  SettingsFirestoreService.swift
//  Apollio
//
//  Created by Zahra on 31/12/2026.
//
//  The REAL (Firebase) version of the settings service:
//    • Bad words list      config/badWords            { words: [String] }   (admins write, everyone signed in reads)
//    • Report a problem    problemReports/{id}        { fromEmail, message, userId, attachmentCount, createdAt }
//                          problemReports/{id}/attachments/{n}   { data }   (one picture each)
//  The Free Spark plan can't send emails by itself, so the message is saved here and the admins /
//  the team read it in the Firebase console (Firestore → problemReports).
//  The admin profile (name, username, picture) is still the demo one: it was not part of this change.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import UIKit

@MainActor
final class FirestoreAdminSettingsService: AdminSettingsService {
    private let db = Firestore.firestore()
    /// Only for the admin profile screen, which still uses demo data.
    private let profileDemo = MockAdminSettingsService()

    /// Used the first time, before anybody saved a list.
    private static let starterWords = ["spam", "scam", "idiot", "stupid", "loser", "dumb"]
    /// One Firestore document can hold about 1 MB, so every picture gets its own document.
    private static let maxPictureBytes = 700_000

    // MARK: Profile (demo for now)

    func fetchProfile() async throws -> AdminProfile {
        try await profileDemo.fetchProfile()
    }

    func saveProfile(_ profile: AdminProfile) async throws {
        try await profileDemo.saveProfile(profile)
    }

    // MARK: Bad words

    private var badWordsDocument: DocumentReference {
        db.collection("config").document("badWords")
    }

    func fetchBadWords() async throws -> [String] {
        try await ServiceError.wrap {
            let snapshot = try await badWordsDocument.getDocument()
            guard snapshot.exists else { return Self.starterWords }
            return snapshot.data()?["words"] as? [String] ?? []
        }
    }

    func saveBadWords(_ words: [String]) async throws {
        _ = try await ServiceError.wrap {
            try await badWordsDocument.setData(["words": words])
        }
    }

    // MARK: Report a problem

    func sendProblemReport(from email: String, message: String, attachments: [Data]) async throws {
        _ = try await ServiceError.wrap {
            guard let uid = Auth.auth().currentUser?.uid else { throw ServiceError.permissionDenied }

            let report = db.collection("problemReports").document()
            let batch = db.batch()
            batch.setData([
                "fromEmail": email,
                "message": message,
                "userId": uid,
                "attachmentCount": attachments.count,
                "createdAt": FieldValue.serverTimestamp()
            ], forDocument: report)

            for (index, picture) in attachments.enumerated() {
                let data = Self.smaller(picture)
                batch.setData(["data": data], forDocument: report.collection("attachments").document(String(index)))
            }
            try await batch.commit()
        }
    }

    /// Makes a picture smaller until it fits in one document.
    private static func smaller(_ data: Data) -> Data {
        var current = data
        var quality: CGFloat = 0.5
        while current.count > maxPictureBytes, quality > 0.1, let image = UIImage(data: current) {
            current = image.jpegData(compressionQuality: quality) ?? current
            quality -= 0.15
        }
        return current
    }
}

enum AdminSettingsServiceFactory {
    /// Real Firestore when Firebase is on, the demo one otherwise (previews, no GoogleService-Info.plist).
    @MainActor
    static func make() -> any AdminSettingsService {
        FirebaseSetup.isConfigured ? FirestoreAdminSettingsService() : MockAdminSettingsService()
    }
}
