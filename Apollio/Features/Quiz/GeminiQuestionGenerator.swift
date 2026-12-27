//
//  GeminiQuestionGenerator.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

// This file only compiles once FirebaseAILogic is added to the project.
// Until then Swift skips it and the app uses MockQuestionGenerator.
#if canImport(FirebaseAILogic)

import Foundation
import FirebaseAILogic

/// Real AI question generation with Gemini through Firebase AI Logic
/// (Gemini Developer API, free on the Spark plan). No API key in code:
/// Firebase handles access, protected by App Check.
final class GeminiQuestionGenerator: QuizQuestionGenerator {
    enum GeneratorError: LocalizedError {
        case serviceUnavailable
        case emptyResponse
        case noQuestions

        var errorDescription: String? {
            switch self {
            case .serviceUnavailable: "The AI service isn't available right now. Please try again in a moment."
            case .emptyResponse: "The AI didn't answer. Please try again."
            case .noQuestions: "The AI didn't return any usable questions. Try again or change the topic."
            }
        }
    }

    /// The shape Gemini must answer in (structured JSON output).
    private struct GeneratedList: Decodable {
        let questions: [GeneratedItem]
    }

    private struct GeneratedItem: Decodable {
        let text: String
        let isTrueFalse: Bool
        let options: [String]
        let correctIndex: Int
    }

    /// No-cost models, tried in order. If the first one is busy (for example
    /// "overloaded"), the next one answers instead.
    private static let modelNames = ["gemini-3.8-flash", "gemini-3.5-flash-lite"]

    private let models: [GenerativeModel]

    init() {
        let schema = Schema.object(properties: [
            "questions": .array(items: .object(properties: [
                "text": .string(description: "The question. For true or false, a statement that is either true or false."),
                "isTrueFalse": .boolean(description: "true for a true or false question, false for multiple choice."),
                "options": .array(items: .string(), description: "Exactly 4 different choices for multiple choice. Exactly True and False for true or false."),
                "correctIndex": .integer(description: "Position of the correct answer in options, counting from 0.")
            ]))
        ])
        let config = GenerationConfig(responseMIMEType: "application/json", responseSchema: schema)
        let ai = FirebaseAI.firebaseAI(backend: .googleAI())

        models = Self.modelNames.map { ai.generativeModel(modelName: $0, generationConfig: config) }
    }

    func generate(_ request: QuestionRequest) async throws -> [Question] {
        let text = prompt(for: request)

        // Ask each model in turn until one answers. Technical details go to the
        // Xcode console only; the user sees a short, clear message.
        var answer: GenerateContentResponse?
        for (index, model) in models.enumerated() {
            do {
                answer = try await model.generateContent(text)
                break
            } catch {
                print("⚠️ Gemini request failed (\(Self.modelNames[index])): \(error)")
            }
        }
        guard let response = answer else { throw GeneratorError.serviceUnavailable }

        guard let json = response.text, let data = json.data(using: .utf8) else {
            throw GeneratorError.emptyResponse
        }

        let list: GeneratedList
        do {
            list = try JSONDecoder().decode(GeneratedList.self, from: data)
        } catch {
            print("⚠️ Gemini answer wasn't valid JSON: \(error)")
            throw GeneratorError.noQuestions
        }

        let questions = list.questions.compactMap { makeQuestion(from: $0, request: request) }
        guard !questions.isEmpty else { throw GeneratorError.noQuestions }
        return Array(questions.prefix(request.count))
    }

    // MARK: Prompt

    private func prompt(for request: QuestionRequest) -> String {
        let typeText = switch request.type {
        case .multipleChoice: "All questions are multiple choice with 4 options."
        case .trueFalse:      "All questions are true or false."
        case .mixed:          "Mix multiple choice questions (4 options) and true or false questions."
        }
        let languageText = request.language == "ar"
            ? "Write the questions and multiple choice options in Arabic. Keep true or false options as True and False."
            : "Write everything in English."

        var text = """
            You write quiz questions for a mobile quiz app. \
            Every question has exactly one correct answer. \
            Keep questions and answers short and factually correct.
            Write \(request.count) \(request.difficulty.rawValue) quiz questions.
            \(typeText)
            \(languageText)
            """
        if !request.topic.isEmpty {
            text += "\nTopic: \(request.topic)"
        }
        if !request.notes.isEmpty {
            text += "\nUse only these notes as the source:\n\(request.notes.prefix(8000))"
        }
        return text
    }

    // MARK: Checking the answer

    /// Turns one AI answer into a shared Question, or nil if it isn't usable.
    private func makeQuestion(from item: GeneratedItem, request: QuestionRequest) -> Question? {
        let text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        // Respect the type the user asked for.
        if request.type == .multipleChoice && item.isTrueFalse { return nil }
        if request.type == .trueFalse && !item.isTrueFalse { return nil }

        if item.isTrueFalse {
            guard (0...1).contains(item.correctIndex) else { return nil }
            return Question(type: .trueFalse, text: text, options: ["True", "False"],
                            correctIndex: item.correctIndex)
        }

        let options = item.options
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard (Question.minimumOptions...Question.maximumOptions).contains(options.count),
              options.indices.contains(item.correctIndex)
        else { return nil }

        return Question(type: .multipleChoice, text: text, options: options,
                        correctIndex: item.correctIndex)
    }
}

#endif
