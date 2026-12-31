//
//  GenerateWithAIViewModel.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// Logic for Generate with AI (Feature 14): the form, generating, and reviewing
/// the questions before they're added to the quiz.
@Observable
final class GenerateWithAIViewModel {
    static let countOptions = [5, 10, 15, 20]
    static let languageOptions = ["en", "ar"]

    private let generator: any QuizQuestionGenerator
    /// The quiz being created. Chosen questions are added to it on Continue.
    private let draft: QuizDraft

    // Form
    var topic = ""
    var notes = ""
    var count = 10
    var difficulty: Quiz.Difficulty
    var type: GeneratedQuestionType = .multipleChoice
    var language: String

    // State
    var showErrors = false
    var isGenerating = false
    var errorMessage: String? = nil
    var goToReview = false

    /// The generated questions, kept in their own draft so the existing
    /// Edit question screen can edit and delete them.
    let results = QuizDraft()
    /// IDs of the questions the user wants to add (all of them at first).
    var selectedIDs: Set<String> = []
    /// The question being redone, to show a spinner on its card.
    var redoingID: String? = nil

    init(draft: QuizDraft, generator: any QuizQuestionGenerator) {
        self.draft = draft
        self.generator = generator
        // Start with the quiz's own difficulty and language.
        difficulty = draft.difficulty
        language = draft.language
    }

    static func languageTitle(_ code: String) -> String {
        code == "ar" ? "العربية" : "English"
    }

    // MARK: Validation

    /// A topic or some notes are needed (Figma: "Add a topic or paste your notes").
    var topicError: String? {
        guard showErrors, trimmed(topic).isEmpty, trimmed(notes).isEmpty else { return nil }
        return L("Add a topic or paste your notes")
    }

    private var request: QuestionRequest {
        QuestionRequest(topic: trimmed(topic), notes: trimmed(notes), count: count,
                        difficulty: difficulty, type: type, language: language)
    }

    // MARK: Generating

    func generate() async {
        showErrors = true
        guard topicError == nil else { return }

        isGenerating = true
        errorMessage = nil
        do {
            let questions = try await generator.generate(request)
            results.questions = questions
            selectedIDs = Set(questions.map(\.id))
            goToReview = true
        } catch {
            errorMessage = L("Couldn't generate questions. \(error.localizedDescription)")
        }
        isGenerating = false
    }

    /// Replaces one question with a new one on the same topic.
    func redo(_ question: Question) async {
        guard let index = results.questions.firstIndex(where: { $0.id == question.id }) else { return }
        redoingID = question.id
        errorMessage = nil

        var single = request
        single.count = 1
        // Keep the same kind of question when the user chose "Mixed".
        if type == .mixed {
            single.type = question.type == .trueFalse ? .trueFalse : .multipleChoice
        }

        do {
            if let fresh = try await generator.generate(single).first {
                results.replaceQuestion(at: index, with: fresh)
                if selectedIDs.remove(question.id) != nil {
                    selectedIDs.insert(fresh.id)
                }
            }
        } catch {
            errorMessage = L("Couldn't redo the question. \(error.localizedDescription)")
        }
        redoingID = nil
    }

    // MARK: Reviewing

    func isSelected(_ question: Question) -> Bool {
        selectedIDs.contains(question.id)
    }

    func toggleSelected(_ question: Question) {
        if selectedIDs.contains(question.id) {
            selectedIDs.remove(question.id)
        } else {
            selectedIDs.insert(question.id)
        }
    }

    func delete(_ question: Question) {
        guard let index = results.questions.firstIndex(where: { $0.id == question.id }) else { return }
        results.removeQuestion(at: index)
        selectedIDs.remove(question.id)
    }

    /// Only questions still in the list count (one might have been deleted on Edit question).
    var selectedCount: Int {
        results.questions.filter { selectedIDs.contains($0.id) }.count
    }

    /// Adds the chosen questions to the quiz, in order.
    func addSelectedToQuiz() {
        let chosen = results.questions.filter { selectedIDs.contains($0.id) }
        chosen.forEach { draft.add($0) }
        draft.language = language
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
