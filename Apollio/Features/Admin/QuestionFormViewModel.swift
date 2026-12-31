//
//  QuestionFormViewModel.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class QuestionFormViewModel {
    static let maxOptions = 4   // the schema allows 2 to 4 answers

    // Input
    var questionText = ""
    var options = ["", "", ""]
    var correctIndex: Int?

    // Errors
    var questionError: String?
    var optionErrors: [String?] = [nil, nil, nil]
    var correctError: String?

    private(set) var isSaving = false
    private(set) var loadFailed = false
    private(set) var saveError: String?
    /// Becomes true after saving (the view then goes back).
    private(set) var didSave = false

    let quizID: String
    /// nil = adding a new question, otherwise editing that question.
    let questionID: String?
    private let service: any AdminContentService
    private var hasLoaded = false

    init(quizID: String, questionID: String?, service: any AdminContentService) {
        self.quizID = quizID
        self.questionID = questionID
        self.service = service
    }

    var isEditing: Bool { questionID != nil }
    var screenTitle: String { isEditing ? "Edit Question" : "Add Question" }
    var saveButtonTitle: String { isEditing ? "Save Changes" : "Add question" }
    var canAddOption: Bool { options.count < Self.maxOptions }

    var correctLetter: String? {
        guard let correctIndex, options.indices.contains(correctIndex) else { return nil }
        return Self.letter(correctIndex)
    }

    /// 0 → "A", 1 → "B", ...
    static func letter(_ index: Int) -> String {
        String(UnicodeScalar(UInt8(65 + index)))
    }

    // MARK: Loading (edit mode fills the form once)

    func load() async {
        guard isEditing, !hasLoaded else { return }
        do {
            let quiz = try await service.fetchQuiz(id: quizID)
            guard let question = quiz.questions.first(where: { $0.id == questionID }) else {
                loadFailed = true
                return
            }
            questionText = question.text
            options = question.options
            optionErrors = Array(repeating: nil, count: question.options.count)
            correctIndex = question.correctIndex
            hasLoaded = true
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    // MARK: Options

    func addOption() {
        guard canAddOption else { return }
        options.append("")
        optionErrors.append(nil)
    }

    // MARK: Validate + save

    @discardableResult
    func validate() -> Bool {
        questionError = questionText.adminTrimmed.isEmpty ? "Write the question first" : nil

        optionErrors = options.enumerated().map { index, text in
            text.adminTrimmed.isEmpty ? L("Option \(Self.letter(index)) can't be empty") : nil
        }

        if let correctIndex, options.indices.contains(correctIndex) {
            correctError = nil
        } else {
            correctError = "Choose the correct option"
        }

        return questionError == nil && optionErrors.allSatisfy { $0 == nil } && correctError == nil
    }

    func save() async {
        guard !isSaving, validate(), let correct = correctIndex else { return }

        isSaving = true
        defer { isSaving = false }

        do {
            var quiz = try await service.fetchQuiz(id: quizID)
            let question = ManagedQuestion(
                id: questionID ?? UUID().uuidString,
                text: questionText.adminTrimmed,
                options: options.map(\.adminTrimmed),
                correctIndex: correct
            )

            if let questionID, let index = quiz.questions.firstIndex(where: { $0.id == questionID }) {
                quiz.questions[index] = question
            } else {
                quiz.questions.append(question)
            }

            try await service.updateQuiz(quiz)
            didSave = true
        } catch {
            saveError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}

private extension String {
    var adminTrimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
