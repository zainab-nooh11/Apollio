//
//  QuizQuestionGenerator.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation

/// What kind of questions the AI should write (Figma: Question type).
enum GeneratedQuestionType: String, CaseIterable, Identifiable {
    case multipleChoice, trueFalse, mixed

    var id: Self { self }

    var title: String {
        switch self {
        case .multipleChoice: "Multi-choice"
        case .trueFalse:      "True/False"
        case .mixed:          "Mixed"
        }
    }
}

/// Everything the user chose on Create with AI assist.
struct QuestionRequest {
    var topic: String
    var notes: String
    var count: Int
    var difficulty: Quiz.Difficulty
    var type: GeneratedQuestionType
    /// "en" or "ar" (Quiz.language).
    var language: String
}

/// Writes quiz questions for a request (Feature 14). Returns them in the shared
/// `Question` format, each with its correct answer.
protocol QuizQuestionGenerator: AnyObject {
    func generate(_ request: QuestionRequest) async throws -> [Question]
}

/// The generator the app uses: Gemini when the FirebaseAILogic library is in
/// the project and Firebase has started; otherwise the test generator, so the
/// app never crashes for a teammate without GoogleService-Info.plist.
enum QuestionGenerators {
    static func current() -> any QuizQuestionGenerator {
        #if canImport(FirebaseAILogic)
        if FirebaseSetup.isConfigured {
            return GeminiQuestionGenerator()
        }
        #endif
        return MockQuestionGenerator()
    }
}

/// Pretend AI for building and testing the screens. Waits a moment, then
/// returns sample questions about the topic.
final class MockQuestionGenerator: QuizQuestionGenerator {
    func generate(_ request: QuestionRequest) async throws -> [Question] {
        try await Task.sleep(for: .seconds(2))

        let topic = request.topic.isEmpty ? "your notes" : request.topic
        return (1...request.count).map { number in
            let isTrueFalse = switch request.type {
            case .multipleChoice: false
            case .trueFalse:      true
            case .mixed:          number.isMultiple(of: 3)
            }

            if isTrueFalse {
                return Question(
                    type: .trueFalse,
                    text: "Sample statement \(number) about \(topic) is true.",
                    options: ["True", "False"],
                    correctIndex: Int.random(in: 0...1)
                )
            }
            return Question(
                type: .multipleChoice,
                text: "Sample question \(number) about \(topic)?",
                options: ["Answer A", "Answer B", "Answer C", "Answer D"],
                correctIndex: Int.random(in: 0...3)
            )
        }
    }
}
