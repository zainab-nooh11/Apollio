//
//  FirestoreQuizService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// QuizService backed by Firestore:
///   quizzes/{id}                   the quiz, with questions but no correct answers
///   quizzes/{id}/private/answers   { answers: { questionId: correctIndex } }
///   shareCodes/{code}              { quizId, ownerId } — keeps share codes unique
/// Answers are joined back in for the owner, admins and hosts (`quiz(id:)`, `quizzes(ownedBy:)`).
/// `publicQuizzes()` leaves them hidden (`Question.hiddenAnswer`).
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

    /// The quiz with its correct answers when the user may see them
    /// (owner, admin, or a host of a published public quiz).
    func quiz(id: String) async throws -> Quiz? {
        try await ServiceError.wrap {
            guard let quiz = try FirestoreCoding.decode(Quiz.self, from: try await quizzes.document(id).getDocument())
            else { return nil }
            return await withAnswers(quiz)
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
            let owned = FirestoreCoding.decodeAll(Quiz.self, from: snapshot)
            var complete: [Quiz] = []
            for quiz in owned {
                complete.append(await withAnswers(quiz))
            }
            return Self.newestFirst(complete)
        }
    }

    func quizCount(ownedBy ownerId: String) async throws -> Int {
        try await ServiceError.wrap {
            let query = quizzes.whereField("ownerId", isEqualTo: ownerId)
            return try await query.count.getAggregation(source: .server).count.intValue
        }
    }

    func updateOwnerName(_ name: String, ownedBy ownerId: String) async throws {
        try await ServiceError.wrap {
            let owned = try await quizzes.whereField("ownerId", isEqualTo: ownerId).getDocuments(source: .server).documents
            // Quizzes an admin removed can't be changed.
            let outdated = owned.filter { $0.get("ownerName") as? String != name && $0.get("status") as? String != Quiz.Status.removed.rawValue }
            try await FirestoreCoding.update(outdated.map(\.reference), with: ["ownerName": name], in: db)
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
            let batch = db.batch()
            batch.setData(data, forDocument: quizzes.document(quiz.id))
            setAnswers(of: quiz, in: batch)
            try await batch.commit()
        }
    }

    func update(_ quiz: Quiz) async throws {
        try await ServiceError.wrap {
            var data = try Self.fields(for: quiz)
            Self.protectedFields.forEach { data.removeValue(forKey: $0) }
            let batch = db.batch()
            batch.setData(data, forDocument: quizzes.document(quiz.id), merge: true)
            setAnswers(of: quiz, in: batch)
            try await batch.commit()
        }
    }

    func delete(_ quiz: Quiz) async throws {
        try await ServiceError.wrap {
            let batch = db.batch()
            batch.deleteDocument(quizzes.document(quiz.id))
            batch.deleteDocument(answers(of: quiz.id))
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

    // MARK: Answers

    private func answers(of quizId: String) -> DocumentReference {
        quizzes.document(quizId).collection("private").document("answers")
    }

    /// Fills in the correct answers if the user may read them. Otherwise the quiz
    /// is returned as it is (answers stay hidden).
    private func withAnswers(_ quiz: Quiz) async -> Quiz {
        guard let snapshot = try? await answers(of: quiz.id).getDocument(),
              let key = snapshot.get("answers") as? [String: Int]
        else { return quiz }
        var quiz = quiz
        for index in quiz.questions.indices {
            if let answer = key[quiz.questions[index].id] {
                quiz.questions[index].correctIndex = answer
            }
        }
        return quiz
    }

    /// Saves the known answers. If some are hidden (the quiz was loaded without them),
    /// they're merged so the saved ones are kept.
    private func setAnswers(of quiz: Quiz, in batch: WriteBatch) {
        let known = quiz.questions.filter { !$0.isAnswerHidden }
        guard !known.isEmpty else { return }
        let key = Dictionary(known.map { ($0.id, $0.correctIndex) }, uniquingKeysWith: { _, last in last })
        batch.setData(["answers": key], forDocument: answers(of: quiz.id),
                      merge: known.count < quiz.questions.count)
    }

    // MARK: Helpers

    /// The quiz as document fields, without correct answers. "No time limit" is saved
    /// as null, so it also clears an earlier limit when merging.
    private static func fields(for quiz: Quiz) throws -> [String: Any] {
        var data = try FirestoreCoding.encode(quiz)
        if var questions = data["questions"] as? [[String: Any]] {
            for index in questions.indices {
                questions[index].removeValue(forKey: "correctIndex")
            }
            data["questions"] = questions
        }
        data["secondsPerQuestion"] = quiz.secondsPerQuestion ?? NSNull()
        data["updatedAt"] = FieldValue.serverTimestamp()
        return data
    }

    private static func newestFirst(_ quizzes: [Quiz]) -> [Quiz] {
        quizzes.sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
    }
}
