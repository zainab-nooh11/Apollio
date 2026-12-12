//
//  QuizDraft.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// The quiz being created, shared by every screen of the creator flow
/// (details → questions → review → settings). It uses the shared types from
/// Core/Models, so it can become a `Quiz` and be saved to Firebase.
@Observable
final class QuizDraft {
    // Quiz details (step 1)
    var title = ""
    var details = ""
    /// QuizCategory.id, nil until the user picks one.
    var categoryId: String? = nil
    var difficulty: Quiz.Difficulty = .easy
    /// 10, 20 or 30 seconds. nil means no time limit.
    var secondsPerQuestion: Int? = 10
    var visibility: ContentVisibility = .public

    // Settings (step 4)
    var shuffleQuestions = true
    var shuffleAnswers = true

    // Questions (step 2)
    var questions: [Question] = []

    // Categories for the picker (loaded from Firebase)
    var categories: [QuizCategory] = []
    var isLoadingCategories = false
    var categoriesError: String? = nil

    var countText: String {
        let count = questions.count
        return "\(count) \(count == 1 ? "question" : "questions") added"
    }

    /// "20 seconds" or "No time limit"
    var timeText: String {
        secondsPerQuestion.map { "\($0) seconds" } ?? "No time limit"
    }

    /// Name of the chosen category, for showing in the picker.
    var categoryName: String? {
        categories.first { $0.id == categoryId }?.name
    }

    func add(_ question: Question) {
        questions.append(question)
    }

    /// Loads the categories creators can pick (only the visible ones).
    func loadCategories(from service: any CategoryService) async {
        isLoadingCategories = true
        categoriesError = nil
        do {
            let all = try await service.categories()
            categories = all.filter { $0.isVisible }
        } catch {
            categoriesError = error.localizedDescription
        }
        isLoadingCategories = false
    }

    /// Turns the draft into a shared `Quiz`, ready to save (Stage 3).
    /// The owner comes from the signed-in user: session.currentUser.
    func makeQuiz(id: String, ownerId: String, ownerName: String) -> Quiz {
        Quiz(
            id: id,
            ownerId: ownerId,
            ownerName: ownerName,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: details.trimmingCharacters(in: .whitespacesAndNewlines),
            categoryId: categoryId ?? "",
            difficulty: difficulty,
            secondsPerQuestion: secondsPerQuestion,
            visibility: visibility,
            status: .draft,
            shuffleQuestions: shuffleQuestions,
            shuffleAnswers: shuffleAnswers,
            questions: questions
        )
    }

    /// Sample data for previews.
    static var sample: QuizDraft {
        let draft = QuizDraft()
        draft.secondsPerQuestion = 20
        draft.questions = [
            Question(text: "What is Bahrain's capital?", options: ["Manama", "Muharraq", "Riffa"], correctIndex: 0),
            Question(text: "When was the Dilmun era?", options: ["3rd millennium BCE", "1st century CE"], correctIndex: 0),
            Question(text: "Where is Qal'at al-Bahrain?", options: ["Seef", "Hamad Town"], correctIndex: 0)
        ]
        return draft
    }
}
