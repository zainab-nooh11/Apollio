//
//  ReviewReportViewModel.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class ReviewReportViewModel {
    private(set) var report: ManagedReport?
    /// For a reported question: the quiz it belongs to (so we can show the question and its answers).
    private(set) var quiz: ManagedQuiz?
    var notifyCreator = false

    private(set) var loadFailed = false
    private(set) var isWorking = false
    private(set) var actionError: String?
    var isConfirmingDelete = false
    /// Becomes true after the report was resolved (the view then goes back to the list).
    private(set) var didFinish = false

    private let reportID: String
    private let service: any AdminContentService

    init(reportID: String, service: any AdminContentService) {
        self.reportID = reportID
        self.service = service
    }

    /// The reported question, when the report is about a question.
    var question: ManagedQuestion? {
        guard report?.targetKind == .question else { return nil }
        return quiz?.questions.first { $0.id == report?.targetID }
    }

    /// The first (blue) button: look at the thing that was reported.
    var primaryActionTitle: String {
        switch report?.targetKind {
        case .question:  L("Edit Question")
        case .quiz:      L("View Quiz")
        case .challenge: L("View Challenge")
        case .user:      L("View Player")
        case nil:        ""
        }
    }

    /// The red button. Players are never deleted from here: warn or suspend them from their own page.
    var deleteActionTitle: String? {
        switch report?.targetKind {
        case .question:  L("Delete Question")
        case .quiz:      L("Delete Quiz")
        case .challenge: L("Delete Challenge")
        case .user, nil: nil
        }
    }

    // MARK: Loading

    func load() async {
        do {
            let loaded = try await service.fetchReport(id: reportID)
            report = loaded
            notifyCreator = loaded.notifyCreator
            if loaded.targetKind == .question, let quizID = loaded.quizID {
                quiz = try? await service.fetchQuiz(id: quizID)
            }
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    // MARK: Actions

    /// Called when the "Notify the creator" switch changes.
    func saveNotifyCreator() async {
        guard let report, report.notifyCreator != notifyCreator else { return }
        do {
            try await service.setReportNotifiesCreator(id: reportID, notify: notifyCreator)
            self.report?.notifyCreator = notifyCreator
        } catch {
            // It didn't work, so put the switch back the way it was.
            notifyCreator = report.notifyCreator
        }
    }

    func markResolved() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await service.resolveReport(id: reportID)
            didFinish = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    /// Deletes what was reported, then marks the report as resolved.
    func deleteReportedItem() async {
        guard let report, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            switch report.targetKind {
            case .question:
                if let quizID = report.quizID {
                    var updated = try await service.fetchQuiz(id: quizID)
                    updated.questions.removeAll { $0.id == report.targetID }
                    try await service.updateQuiz(updated)
                }
            case .quiz:
                try await service.deleteQuiz(id: report.targetID)
            case .challenge:
                try await service.deleteChallenge(id: report.targetID)
            case .user:
                break
            }
            try await service.resolveReport(id: reportID)
            didFinish = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
