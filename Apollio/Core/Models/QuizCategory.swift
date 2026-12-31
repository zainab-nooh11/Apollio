//
//  QuizCategory.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// A quiz category, managed by administrators (Feature 8).
/// Firestore: categories/{id}. Quizzes store the category's `id`, not its name,
/// so renaming a category updates every quiz automatically.
struct QuizCategory: Identifiable, Hashable, Codable, Sendable {
    let id: String
    var name: String
    var description: String = ""
    /// When false, creators can't pick it for new quizzes (Design Document: "Visible to creators").
    var isVisible = true
    /// Bahrain-focused categories (history, culture, landmarks).
    var isBahrain = false

    /// The Bahrain categories in FIREBASE_SCHEMA.md. They count for badges even if one is deleted.
    static let bahrainIds: Set<String> = ["bahrain-history", "bahrain-culture"]
}

extension QuizCategory {
    /// Sample data for previews and the mock services.
    static let samples: [QuizCategory] = [
        QuizCategory(id: "general", name: "General Knowledge"),
        QuizCategory(id: "science", name: "Tech & Science"),
        QuizCategory(id: "sports", name: "Sports"),
        QuizCategory(id: "history", name: "History"),
        QuizCategory(id: "bahrain-history", name: "Bahrain History", isBahrain: true),
        QuizCategory(id: "bahrain-culture", name: "Bahrain Culture & Landmarks", isBahrain: true)
    ]
}
