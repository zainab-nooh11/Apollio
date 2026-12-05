//
//  QuizDraft.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

struct DraftQuestion: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var options: [String]

    /// For now the first option (A) is the correct answer.
    var correctAnswer: String { options.first ?? "" }
}

@Observable
final class QuizDraft {
    // Quiz details (step 1)
    var title = ""
    var details = ""
    var category: String? = nil
    var difficulty = "Easy"
    var timePerQuestion = "10s"
    var visibility = "Public"

    // Settings (step 4)
    var shuffleQuestions = true
    var shuffleAnswers = true

    // Questions (step 2)
    var questions: [DraftQuestion] = []

    var countText: String {
        let count = questions.count
        return "\(count) \(count == 1 ? "question" : "questions") added"
    }

    /// "20s" becomes "20 seconds", "None" becomes "No time limit".
    var timeText: String {
        if timePerQuestion == "None" { return "No time limit" }
        return timePerQuestion.replacingOccurrences(of: "s", with: " seconds")
    }

    func add(_ question: DraftQuestion) {
        questions.append(question)
    }

    /// Sample data for previews.
    static var sample: QuizDraft {
        let draft = QuizDraft()
        draft.timePerQuestion = "20s"
        draft.questions = [
            DraftQuestion(text: "What is Bahrain's capital?", options: ["Manama", "Muharraq", "Riffa"]),
            DraftQuestion(text: "When was the Dilmun era?", options: ["3rd millennium BCE", "1st century CE"]),
            DraftQuestion(text: "Where is Qal'at al-Bahrain?", options: ["Seef", "Hamad Town"])
        ]
        return draft
    }
}
