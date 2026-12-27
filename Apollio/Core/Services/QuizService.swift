//
//  QuizService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Shared access to quizzes, used by quiz creation (Features 13–16),
/// challenge setup (Feature 2) and moderation (Feature 7).
/// FirestoreQuizService is the real one; MockQuizService is for previews.
/// Errors are ServiceError.
protocol QuizService: AnyObject {
    /// An ID for a new quiz. Nothing is saved until `create`.
    func newQuizID() -> String
    func quiz(id: String) async throws -> Quiz?
    /// Finds a published quiz by its share code (Feature 16).
    func quiz(shareCode: String) async throws -> Quiz?
    /// The user's own quizzes (drafts included), most recently updated first.
    func quizzes(ownedBy ownerId: String) async throws -> [Quiz]
    /// How many quizzes the user owns (drafts included), without loading them (Profile).
    func quizCount(ownedBy ownerId: String) async throws -> Int
    /// Updates the creator's name copied into their quizzes, after they rename themselves.
    func updateOwnerName(_ name: String, ownedBy ownerId: String) async throws
    /// Published public quizzes, most recently updated first.
    func publicQuizzes() async throws -> [Quiz]
    /// Saves a new quiz. Its `id` should come from `newQuizID()`.
    func create(_ quiz: Quiz) async throws
    /// Saves changes to the details, settings, status and questions.
    /// Counters (plays, reports) and the owner can't be changed here.
    func update(_ quiz: Quiz) async throws
    /// Permanently deletes the quiz and frees its share code.
    func delete(_ quiz: Quiz) async throws
    /// The quiz's share code, creating a unique one the first time.
    func shareCode(for quiz: Quiz) async throws -> String
}
