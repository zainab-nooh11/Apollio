//
//  QuizDetailViewModel.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class QuizDetailViewModel {
    private(set) var quiz: ManagedQuiz?
    private(set) var loadFailed = false
    private(set) var isWorking = false
    private(set) var actionError: String?

    // Edit mode (Figma: QuizDetail-Edit)
    private(set) var isEditing = false
    var nameDraft = ""
    var categoryDraft = ""
    var nameError: String?
    var categoryError: String?

    var isConfirmingDelete = false
    private(set) var didDelete = false

    let quizID: String
    private let service: any AdminContentService

    init(quizID: String, service: any AdminContentService) {
        self.quizID = quizID
        self.service = service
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

    // MARK: Edit

    func startEditing() {
        guard let quiz else { return }
        nameDraft = quiz.title
        categoryDraft = quiz.category
        nameError = nil
        categoryError = nil
        isEditing = true
    }

    func saveChanges() async {
        guard !isWorking else { return }

        let name = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = categoryDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        nameError = name.isEmpty ? "Quiz name is required" : nil
        categoryError = category.isEmpty ? "Category is required" : nil
        guard nameError == nil, categoryError == nil else { return }

        isWorking = true
        defer { isWorking = false }

        do {
            // Take the newest copy first, because questions may have been added while editing.
            var updated = try await service.fetchQuiz(id: quizID)
            updated.title = name
            updated.category = category
            try await service.updateQuiz(updated)
            quiz = updated
            isEditing = false
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    // MARK: Delete

    func deleteQuiz() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await service.deleteQuiz(id: quizID)
            didDelete = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
