//
//  CategoryService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Shared access to quiz categories. Everyone can read them; only administrators
/// can save or delete them (Feature 8). Errors are ServiceError.
protocol CategoryService: AnyObject {
    /// All categories, sorted by name. Creators should only offer `isVisible` ones.
    func categories() async throws -> [QuizCategory]
    /// Adds the category, or saves changes if it exists. An empty `id` creates a new one.
    @discardableResult
    func save(_ category: QuizCategory) async throws -> QuizCategory
    func delete(id: String) async throws
    /// How many quizzes use the category (usage statistics, Feature 8).
    func quizCount(inCategory id: String) async throws -> Int
}
