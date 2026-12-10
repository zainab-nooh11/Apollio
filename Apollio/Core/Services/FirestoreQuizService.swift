//
//  FirestoreQuizService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// QuizService backed by Firestore:
///   quizzes/{id}           the quiz (see Quiz)
///   shareCodes/{code}      { quizId, ownerId } — keeps share codes unique
/// Lists are sorted in the app, so no composite indexes are needed.
final class FirestoreQuizService: QuizService {
    private let db = Firestore.firestore()
    private var quizzes: CollectionReference { db.collection("quizzes") }
    private var shareCodes: CollectionReference { db.collection("shareCodes") }

    /// Fields only the server or other features change; `update` never sends them.
    private static let protectedFields = ["ownerId", "playCount", "reportCount", "createdAt", "shareCode"]

    func newQuizID() -> String {
        quizzes.document().documentID
    }

    func quiz(id: String) async throws -> Quiz? {
        try await ServiceError.wrap {
            try FirestoreCoding.decode(Quiz.self, from: try await quizzes.document(id).getDocument())
        }
    }

    func quiz(shareCode: String) async throws -> Quiz? {
        let code = InputValidator.trimmed(shareCode).uppercased()
        guard CodeGenerator.isShareCode(code) else { return nil }
        return try await ServiceError.wrap {
            let reservation = try await shareCodes.document(code).getDocument()
            guard let quizId = reservation.get("quizId") as? String else { return nil }
            return try await quiz(id: quizId)
        }
    }

    func quizzes(ownedBy ownerId: String) async throws -> [Quiz] {
        try await ServiceError.wrap {
            let snapshot = try await quizzes.whereField("ownerId", isEqualTo: ownerId).getDocuments()
            return Self.newestFirst(FirestoreCoding.decodeAll(Quiz.self, from: snapshot))
        }
    }

    func publicQuizzes() async throws -> [Quiz] {
        try await ServiceError.wrap {
            let snapshot = try await quizzes
                .whereField("visibility", isEqualTo: ContentVisibility.public.rawValue)
                .whereField("status", isEqualTo: Quiz.Status.published.rawValue)
                .getDocuments()
            return Self.newestFirst(FirestoreCoding.decodeAll(Quiz.self, from: snapshot))
        }
    }

    func create(_ quiz: Quiz) async throws {
        try await ServiceError.wrap {
            var data = try Self.fields(for: quiz)
            data["playCount"] = 0
            data["reportCount"] = 0
            data["createdAt"] = FieldValue.serverTimestamp()
            data.removeValue(forKey: "shareCode")
            try await quizzes.document(quiz.id).setData(data)
        }
    }

    func update(_ quiz: Quiz) async throws {
        try await ServiceError.wrap {
            var data = try Self.fields(for: quiz)
            Self.protectedFields.forEach { data.removeValue(forKey: $0) }
            try await quizzes.document(quiz.id).setData(data, merge: true)
        }
    }

    func delete(_ quiz: Quiz) async throws {
        try await ServiceError.wrap {
            let batch = db.batch()
            batch.deleteDocument(quizzes.document(quiz.id))
            if let code = quiz.shareCode {
                batch.deleteDocument(shareCodes.document(code))
            }
            try await batch.commit()
        }
    }

    func shareCode(for quiz: Quiz) async throws -> String {
        if let code = quiz.shareCode { return code }
        return try await ServiceError.wrap {
            for _ in 0..<5 {
                let code = CodeGenerator.shareCode()
                let claimed = try await FirestoreReservation.claim(
                    shareCodes.document(code),
                    data: ["quizId": quiz.id, "ownerId": quiz.ownerId],
                    with: [.init(reference: quizzes.document(quiz.id), data: ["shareCode": code], merge: true)],
                    in: db
                )
                if claimed { return code }
            }
            throw ServiceError.codeUnavailable
        }
    }

    // MARK: Helpers

    /// The quiz as document fields. "No time limit" is saved as null, so it also
    /// clears an earlier limit when merging.
    private static func fields(for quiz: Quiz) throws -> [String: Any] {
        var data = try FirestoreCoding.encode(quiz)
        data["secondsPerQuestion"] = quiz.secondsPerQuestion ?? NSNull()
        data["updatedAt"] = FieldValue.serverTimestamp()
        return data
    }

    private static func newestFirst(_ quizzes: [Quiz]) -> [Quiz] {
        quizzes.sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
    }
}
