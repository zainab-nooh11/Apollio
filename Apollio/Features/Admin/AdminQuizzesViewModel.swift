//
//  AdminQuizzesViewModel.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminQuizzesViewModel {
    var searchText = ""
    var filter: QuizFilter = .all

    private(set) var quizzes: [ManagedQuiz] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    private let service: any AdminContentService

    init(service: any AdminContentService) {
        self.service = service
    }

    /// Quizzes after the filter segment and the search box are applied.
    var visibleQuizzes: [ManagedQuiz] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return quizzes.filter { quiz in
            guard filter.includes(quiz.status) else { return false }
            guard !query.isEmpty else { return true }
            return quiz.title.localizedCaseInsensitiveContains(query)
                || quiz.category.localizedCaseInsensitiveContains(query)
                || quiz.creatorName.localizedCaseInsensitiveContains(query)
        }
    }

    func load() async {
        isLoading = quizzes.isEmpty
        defer { isLoading = false }

        do {
            quizzes = try await service.fetchQuizzes()
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }
}
