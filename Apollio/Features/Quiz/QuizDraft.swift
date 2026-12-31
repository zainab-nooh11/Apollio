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
    /// QuizCategory.id of the "Other" category (made in Firebase). Choosing it
    /// lets the creator type their own category name.
    static let otherCategoryId = "other"

    // Quiz details (step 1)
    var title = ""
    var details = ""
    /// QuizCategory.id, nil until the user picks one.
    var categoryId: String? = nil
    /// The category name typed when the category is Other.
    var customCategory = ""
    var difficulty: Quiz.Difficulty = .easy
    /// 10, 20 or 30 seconds. nil means no time limit.
    var secondsPerQuestion: Int? = 10
    var visibility: ContentVisibility = .public
    /// Language of the questions ("en", "ar"…). Kept when editing a quiz.
    var language = "en"

    // Settings (step 4)
    var shuffleQuestions = true
    var shuffleAnswers = true

    // Questions (step 2)
    var questions: [Question] = []

    // Saving (Stage 3)
    /// The quiz's Firebase ID. nil until the first save, so we know to create or update.
    var quizId: String? = nil
    var status: Quiz.Status = .draft
    var isSaving = false
    var saveError: String? = nil

    // Categories for the picker (loaded from Firebase)
    var categories: [QuizCategory] = []
    var isLoadingCategories = false
    var categoriesError: String? = nil

    /// Closes the whole creator flow and goes back to the screen that opened it
    /// (Create Quiz, Quiz Summary or Select Quiz). Set by QuizDetailsView, the
    /// first step; used by Done after publishing. Not shown on screen, so it
    /// isn't observed.
    @ObservationIgnored var closeCreator: (() -> Void)? = nil

    /// A new, empty quiz.
    init() { }

    /// Edit an existing quiz (Part 4c): fills the draft with the quiz's details.
    /// Saving then updates the same quiz instead of creating a new one.
    init(quiz: Quiz) {
        title = quiz.title
        details = quiz.description
        categoryId = quiz.categoryId.isEmpty ? nil : quiz.categoryId
        customCategory = quiz.customCategory ?? ""
        difficulty = quiz.difficulty
        secondsPerQuestion = quiz.secondsPerQuestion
        visibility = quiz.visibility
        language = quiz.language
        shuffleQuestions = quiz.shuffleQuestions
        shuffleAnswers = quiz.shuffleAnswers
        questions = quiz.questions
        quizId = quiz.id
        status = quiz.status
        isEditing = true
    }

    /// True when the draft was opened from an existing quiz (Edit quiz).
    private(set) var isEditing = false

    var countText: String {
        let count = questions.count
        return L("\(count) \(count == 1 ? "question" : "questions") added")
    }

    /// "20 seconds" or "No time limit"
    var timeText: String {
        secondsPerQuestion.map { L("\($0) seconds") } ?? "No time limit"
    }

    /// Name of the chosen category, for showing in the picker.
    var categoryName: String? {
        categories.first { $0.id == categoryId }?.name
    }

    /// True when the creator picked Other, so the category name field shows.
    var isOtherCategory: Bool {
        categoryId == Self.otherCategoryId
    }

    /// The typed name without spaces at the start or end.
    private var trimmedCustomCategory: String {
        customCategory.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Message when Other is picked but no name is typed, or nil when it's fine.
    var customCategoryProblem: String? {
        guard isOtherCategory, trimmedCustomCategory.isEmpty else { return nil }
        return quizText("Write a category name", "اكتب اسم التصنيف")
    }

    func add(_ question: Question) {
        questions.append(question)
    }

    func replaceQuestion(at index: Int, with question: Question) {
        guard questions.indices.contains(index) else { return }
        questions[index] = question
    }

    func removeQuestion(at index: Int) {
        guard questions.indices.contains(index) else { return }
        questions.remove(at: index)
    }

    /// Loads the categories creators can pick (only the visible ones), in
    /// alphabetical order with Other always last.
    func loadCategories(from service: any CategoryService) async {
        isLoadingCategories = true
        categoriesError = nil
        do {
            let all = try await service.categories()
            categories = all
                .filter { $0.isVisible }
                .sorted { first, second in
                    if first.id == Self.otherCategoryId { return false }
                    if second.id == Self.otherCategoryId { return true }
                    return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
                }
        } catch {
            categoriesError = error.localizedDescription
        }
        isLoadingCategories = false
    }

    // MARK: Validation

    /// What's missing before saving, or nil when it's ready.
    /// A draft only needs a title. Publishing needs everything.
    func validationMessage(publishing: Bool) -> String? {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Add a quiz title"
        }
        guard publishing else { return nil }

        if categoryId == nil {
            return "Choose a category"
        }
        if let problem = customCategoryProblem {
            return problem
        }
        if questions.isEmpty {
            return "Add at least one question"
        }
        if let index = questions.firstIndex(where: { !$0.isComplete }) {
            return L("Question \(index + 1) is incomplete")
        }
        return nil
    }

    // MARK: Saving

    /// Saves the quiz to Firebase: as a draft, or published.
    /// The first save creates it; later saves update the same quiz.
    /// Returns true when it worked. On failure, `saveError` has the message.
    func save(publish: Bool, using service: any QuizService, owner: AppUser?) async -> Bool {
        saveError = nil

        if let message = validationMessage(publishing: publish) {
            saveError = message
            return false
        }
        guard let owner else {
            saveError = L("Please sign in again to save your quiz.")
            return false
        }

        isSaving = true
        let isNew = quizId == nil
        let id = quizId ?? service.newQuizID()
        let quiz = makeQuiz(id: id, ownerId: owner.id, ownerName: owner.fullName,
                            status: publish ? .published : .draft)

        do {
            if isNew {
                try await service.create(quiz)
            } else {
                try await service.update(quiz)
            }
            quizId = id
            status = quiz.status
            isSaving = false
            return true
        } catch {
            saveError = error.localizedDescription
            isSaving = false
            return false
        }
    }

    /// Turns the draft into a shared `Quiz`, ready to save.
    /// The owner comes from the signed-in user: session.currentUser.
    func makeQuiz(id: String, ownerId: String, ownerName: String, status: Quiz.Status) -> Quiz {
        Quiz(
            id: id,
            ownerId: ownerId,
            ownerName: ownerName,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: details.trimmingCharacters(in: .whitespacesAndNewlines),
            categoryId: categoryId ?? "",
            // Only kept for Other; any other category doesn't need a typed name.
            customCategory: isOtherCategory && !trimmedCustomCategory.isEmpty ? trimmedCustomCategory : nil,
            difficulty: difficulty,
            secondsPerQuestion: secondsPerQuestion,
            visibility: visibility,
            status: status,
            shuffleQuestions: shuffleQuestions,
            shuffleAnswers: shuffleAnswers,
            language: language,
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
