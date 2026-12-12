//
//  FirestoreChallengeService.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation
import FirebaseFirestore

/// ChallengeService backed by Firestore:
///   challenges/{id}      the challenge (never the question list or answers)
///   joinCodes/{code}     { challengeId, hostId } — keeps 6-digit join codes unique
/// Lists use one-time reads and are sorted in the app, so no composite indexes are needed.
final class FirestoreChallengeService: ChallengeService {
    private let db = Firestore.firestore()
    private var challenges: CollectionReference { db.collection("challenges") }
    private var joinCodes: CollectionReference { db.collection("joinCodes") }

    func newChallengeID() -> String {
        challenges.document().documentID
    }

    func challenge(id: String) async throws -> Challenge? {
        try await ServiceError.wrap {
            try FirestoreCoding.decode(Challenge.self, from: try await challenges.document(id).getDocument())
        }
    }

    func challenges(hostedBy hostId: String) async throws -> [Challenge] {
        try await ServiceError.wrap {
            let snapshot = try await challenges.whereField("hostId", isEqualTo: hostId).getDocuments()
            return FirestoreCoding.decodeAll(Challenge.self, from: snapshot)
                .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
        }
    }

    func saveDraft(_ challenge: Challenge) async throws -> Challenge {
        guard challenge.isNew || challenge.status == .draft else { throw ServiceError.permissionDenied }
        var saved = challenge
        saved.status = .draft
        try await ServiceError.wrap {
            let reference = challenges.document(challenge.id)
            if challenge.isNew {
                try await reference.setData(try Self.newDocument(for: saved))
            } else {
                try await reference.updateData(Self.settings(of: saved))
            }
        }
        saved.createdAt = saved.createdAt ?? .now
        return saved
    }

    func openLobby(_ challenge: Challenge) async throws -> Challenge {
        // Already open (e.g. reopened from My Challenges): nothing to save.
        if challenge.status == .waiting, challenge.joinCode != nil { return challenge }
        guard challenge.isNew || challenge.status == .draft else { throw ServiceError.permissionDenied }

        return try await ServiceError.wrap {
            for _ in 0..<5 {
                let code = CodeGenerator.joinCode()
                var opened = challenge
                opened.status = .waiting
                opened.joinCode = code

                var data = challenge.isNew ? try Self.newDocument(for: opened) : Self.settings(of: opened)
                data["status"] = Challenge.Status.waiting.rawValue
                data["joinCode"] = code

                // The code and the challenge are written in one transaction, so a
                // code is never reserved without its challenge, or the reverse.
                let claimed = try await FirestoreReservation.claim(
                    joinCodes.document(code),
                    data: ["challengeId": challenge.id, "hostId": challenge.hostId],
                    with: [.init(reference: challenges.document(challenge.id), data: data, merge: !challenge.isNew)],
                    in: db
                )
                if claimed {
                    opened.createdAt = opened.createdAt ?? .now
                    return opened
                }
            }
            throw ServiceError.codeUnavailable
        }
    }

    func delete(_ challenge: Challenge) async throws {
        try await ServiceError.wrap {
            let batch = db.batch()
            batch.deleteDocument(challenges.document(challenge.id))
            if let code = challenge.joinCode {
                batch.deleteDocument(joinCodes.document(code))
            }
            try await batch.commit()
        }
    }

    // MARK: Helpers

    /// Settings the host edits in Challenge Settings (Feature 2).
    private static func settings(of challenge: Challenge) -> [String: Any] {
        [
            "name": challenge.name,
            "quizId": challenge.quizId,
            "quizTitle": challenge.quizTitle,
            "categoryId": challenge.categoryId,
            "categoryName": challenge.categoryName,
            "questionCount": challenge.questionCount,
            // "No time limit" is saved as null, so it also clears an earlier limit.
            "secondsPerQuestion": challenge.secondsPerQuestion ?? NSNull(),
            "visibility": challenge.visibility.rawValue,
            "maxPlayers": challenge.maxPlayers
        ]
    }

    /// A complete new document with the starting game state.
    private static func newDocument(for challenge: Challenge) throws -> [String: Any] {
        var data = try FirestoreCoding.encode(challenge)
        data.merge(settings(of: challenge)) { _, new in new }
        data["hostId"] = challenge.hostId
        data["hostName"] = challenge.hostName
        data["status"] = challenge.status.rawValue
        data["playerCount"] = 0
        data["reportCount"] = 0
        data["currentQuestionIndex"] = -1
        data["answersOpen"] = false
        data["createdAt"] = FieldValue.serverTimestamp()
        // Never set at creation.
        for key in ["currentQuestion", "questionStartedAt", "revealedAnswerIndex", "results", "startedAt", "endedAt"] {
            data.removeValue(forKey: key)
        }
        return data
    }
}
