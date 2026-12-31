//
//  Quiz.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// A reusable quiz: details, settings and questions (Features 13–16).
/// Firestore: quizzes/{id}. A challenge is a separate thing that *uses* a quiz.
struct Quiz: Identifiable, Hashable, Codable, Sendable {
    enum Difficulty: String, Codable, CaseIterable, Identifiable, Sendable {
        case easy, medium, hard

        var id: Self { self }
        var title: String { rawValue.capitalized }
    }

    /// Quizzes need no approval: they're usable as soon as they're published
    /// (Design Document p.40). Admins moderate afterwards. No "In Review" or "Rejected".
    enum Status: String, Codable, CaseIterable, Sendable {
        case draft
        case published
        /// Removed by an administrator. Kept so admins can still see it.
        case removed
    }

    /// Time options from the Design Document: 10, 20 or 30 seconds, or no limit.
    static let timeOptions: [Int?] = [10, 20, 30, nil]

    var id: String
    var ownerId: String
    /// Shown in lists without loading the owner's profile.
    var ownerName: String
    var title: String
    var description = ""
    /// QuizCategory.id
    var categoryId: String
    /// The category name the creator typed when the category is "other" (Ejlal, Feature 13).
    /// nil for every other category. Old quizzes don't have it, which is fine.
    var customCategory: String? = nil
    var difficulty: Difficulty = .easy
    /// nil means no time limit.
    var secondsPerQuestion: Int? = 10
    var visibility: ContentVisibility = .public
    var status: Status = .draft
    var shuffleQuestions = true
    var shuffleAnswers = true
    /// Language code of the questions, e.g. "en" or "ar" (AI generation, Feature 14).
    var language = "en"
    var questions: [Question] = []
    /// Quiz sharing code (Feature 16). Different from challenge join codes.
    var shareCode: String?
    /// Updated by the app; see FIREBASE_SCHEMA.md.
    var playCount = 0
    var reportCount = 0
    /// Set by the server.
    var createdAt: Date?
    var updatedAt: Date?

    /// "1 question", "12 questions"
    var questionCountText: String {
        L("\(questions.count) question\(questions.count == 1 ? "" : "s")")
    }

    /// "20 seconds" or "No time limit"
    var timeText: String {
        secondsPerQuestion.map { L("\($0) seconds") } ?? "No time limit"
    }
}
