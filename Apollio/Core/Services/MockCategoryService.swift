//
//  MockCategoryService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// In-memory CategoryService for previews, and for running without GoogleService-Info.plist.
final class MockCategoryService: CategoryService {
    private var stored: [QuizCategory]

    init(categories: [QuizCategory] = QuizCategory.samples) {
        stored = categories
    }

    func categories() async throws -> [QuizCategory] {
        stored.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func save(_ category: QuizCategory) async throws -> QuizCategory {
        var saved = category
        if saved.id.isEmpty {
            saved = QuizCategory(id: UUID().uuidString, name: category.name, description: category.description,
                                 isVisible: category.isVisible, isBahrain: category.isBahrain)
        }
        if let index = stored.firstIndex(where: { $0.id == saved.id }) {
            stored[index] = saved
        } else {
            stored.append(saved)
        }
        return saved
    }

    func delete(id: String) async throws {
        stored.removeAll { $0.id == id }
    }

    func quizCount(inCategory id: String) async throws -> Int {
        Quiz.samples.filter { $0.categoryId == id }.count
    }
}
