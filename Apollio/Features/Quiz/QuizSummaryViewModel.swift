//
//  QuizSummaryViewModel.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// Logic for Quiz Summary (Feature 15): shows one of the user's quizzes,
/// and duplicates or deletes it through the shared QuizService.
@Observable
final class QuizSummaryViewModel {
    private let quizService: any QuizService
    private let categoryService: any CategoryService

    private(set) var quiz: Quiz
    var categoryName: String? = nil

    var isWorking = false
    var workingMessage = ""
    var errorMessage: String? = nil

    var showsDeleteConfirm = false
    var showsDuplicatedToast = false

    init(quiz: Quiz, quizService: any QuizService, categoryService: any CategoryService) {
        self.quiz = quiz
        self.quizService = quizService
        self.categoryService = categoryService
    }

    /// Removed by an administrator: the owner can only look at it or delete it.
    var isRemoved: Bool { quiz.status == .removed }

    var statusTitle: String {
        switch quiz.status {
        case .draft:     L("Draft")
        case .published: L("Published")
        case .removed:   L("Removed")
        }
    }

    /// "Published · History · Medium"
    var detailsText: String {
        [statusTitle, categoryName, quiz.difficulty.title]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    /// Gets the latest copy of the quiz (e.g. after editing it) and its category's name.
    /// Runs every time the screen appears.
    func refresh() async {
        if let latest = try? await quizService.quiz(id: quiz.id) {
            quiz = latest
        }
        // Other: show the name the creator typed.
        if quiz.categoryId == QuizDraft.otherCategoryId,
           let custom = quiz.customCategory, !custom.isEmpty {
            categoryName = custom
            return
        }
        // The quiz only stores the category's id, so look up its name.
        if let categories = try? await categoryService.categories() {
            categoryName = categories.first { $0.id == quiz.categoryId }?.name
        }
    }

    /// Saves a copy as a new draft, without the share code.
    func duplicate() async {
        isWorking = true
        workingMessage = "Duplicating…"
        errorMessage = nil

        var copy = quiz
        copy.id = quizService.newQuizID()
        copy.title = "\(quiz.title) (copy)"
        copy.status = .draft
        copy.shareCode = nil
        copy.playCount = 0
        copy.reportCount = 0
        copy.createdAt = nil
        copy.updatedAt = nil

        do {
            try await quizService.create(copy)
            showsDuplicatedToast = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isWorking = false
    }

    /// Permanently deletes the quiz. Returns true when it worked.
    func delete() async -> Bool {
        isWorking = true
        workingMessage = "Deleting…"
        errorMessage = nil

        do {
            try await quizService.delete(quiz)
            isWorking = false
            return true
        } catch {
            errorMessage = error.localizedDescription
            isWorking = false
            return false
        }
    }
}
