//
//  ReportService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// Lets players (and AI moderation) report a quiz, question, challenge or user.
/// Reviewing reports is part of the admin feature. Errors are ServiceError.
protocol ReportService: AnyObject {
    /// Saves the report as open and adds 1 to the reported item's `reportCount`.
    func submit(_ report: Report) async throws
}

/// ReportService backed by Firestore: reports/{id}.
final class FirestoreReportService: ReportService {
    private let db = Firestore.firestore()

    func submit(_ report: Report) async throws {
        try await ServiceError.wrap {
            var data = try FirestoreCoding.encode(report)
            data["status"] = Report.Status.open.rawValue
            data["createdAt"] = FieldValue.serverTimestamp()
            ["resolution", "resolvedBy", "resolvedAt"].forEach { data.removeValue(forKey: $0) }

            let batch = db.batch()
            batch.setData(data, forDocument: db.collection("reports").document())
            batch.updateData(["reportCount": FieldValue.increment(Int64(1))], forDocument: reportedDocument(for: report))
            try await batch.commit()
        }
    }

    /// The document whose `reportCount` goes up. A question counts against its quiz.
    private func reportedDocument(for report: Report) -> DocumentReference {
        switch report.targetType {
        case .quiz:      db.collection("quizzes").document(report.targetId)
        case .question:  db.collection("quizzes").document(report.quizId ?? report.targetId)
        case .challenge: db.collection("challenges").document(report.targetId)
        case .user:      db.collection("users").document(report.targetId)
        }
    }
}

/// Keeps reports in memory, for previews and running without Firebase.
final class MockReportService: ReportService {
    private(set) var submitted: [Report] = []

    func submit(_ report: Report) async throws {
        submitted.append(report)
    }
}
