//
//  ReviewQuestionViewModel.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class ReviewQuestionViewModel {
    private(set) var quiz: ManagedQuiz?
    private(set) var loadFailed = false
    private(set) var isWorking = false
    private(set) var actionError: String?

    var isConfirmingDelete = false
    private(set) var didDelete = false

    let quizID: String
    let questionID: String
    private let service: any AdminContentService

    init(quizID: String, questionID: String, service: any AdminContentService) {
        self.quizID = quizID
        self.questionID = questionID
        self.service = service
    }

    var question: ManagedQuestion? {
        quiz?.questions.first { $0.id == questionID }
    }

    func load() async {
        do {
            quiz = try await service.fetchQuiz(id: quizID)
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    func deleteQuestion() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            var updated = try await service.fetchQuiz(id: quizID)
            updated.questions.removeAll { $0.id == questionID }
            try await service.updateQuiz(updated)
            didDelete = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
