//
//  SelectQuizViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation
import Observation

@Observable
final class SelectQuizViewModel {
    /// Figma: My Quizzes / Public Quizzes switch.
    enum Source: String, CaseIterable, Identifiable {
        case mine, `public`
        var id: Self { self }
        var title: String { self == .mine ? L("My Quizzes") : L("Public Quizzes") }
    }

    var source: Source = .mine
    var searchText = ""
    private(set) var myQuizzes: [Quiz] = []
    private(set) var publicQuizzes: [Quiz] = []
    /// Own drafts can't be hosted until published; counted for the empty-state hint.
    private(set) var myDraftCount = 0
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private var loaded: Set<Source> = []
    private var categoryNames: [String: String] = [:]

    private let quizService: any QuizService
    private let categoryService: any CategoryService
    private let userId: String

    init(quizService: any QuizService, categoryService: any CategoryService, userId: String) {
        self.quizService = quizService
        self.categoryService = categoryService
        self.userId = userId
    }

    var hasLoadedCurrentSource: Bool { loaded.contains(source) }
    var isSearching: Bool { !InputValidator.trimmed(searchText).isEmpty }

    /// Quizzes for the current switch, filtered by the search text (title or category).
    var visibleQuizzes: [Quiz] {
        let quizzes = source == .mine ? myQuizzes : publicQuizzes
        let query = InputValidator.trimmed(searchText)
        guard !query.isEmpty else { return quizzes }
        return quizzes.filter {
            $0.title.localizedStandardContains(query) || categoryName(for: $0).localizedStandardContains(query)
        }
    }

    func categoryName(for quiz: Quiz) -> String {
        categoryNames[quiz.categoryId] ?? "General"
    }

    /// "Bahrain History · 12 questions", plus the creator for public quizzes.
    func subtitle(for quiz: Quiz) -> String {
        let base = "\(categoryName(for: quiz)) · \(quiz.questionCountText)"
        return source == .public ? "\(base) · by \(quiz.ownerName)" : base
    }

    /// Loads the current switch once (call again with `force` to refresh).
    func load(force: Bool = false) async {
        let source = source
        guard force || !loaded.contains(source) else { return }
        if !loaded.contains(source) { isLoading = true }
        defer { isLoading = false }
        do {
            if categoryNames.isEmpty {
                // Names only; a failure here shouldn't block choosing a quiz.
                let categories = (try? await categoryService.categories()) ?? []
                categoryNames = Dictionary(categories.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
            }
            switch source {
            case .mine:
                let owned = try await quizService.quizzes(ownedBy: userId)
                myQuizzes = owned.filter(Self.isHostable)
                myDraftCount = owned.count { $0.status == .draft }
            case .public:
                // Your own public quizzes are already under My Quizzes.
                publicQuizzes = try await quizService.publicQuizzes()
                    .filter { $0.ownerId != userId && Self.isHostable($0) }
            }
            loaded.insert(source)
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Only published quizzes with questions can be hosted (Firestore rules: canHostQuiz).
    private static func isHostable(_ quiz: Quiz) -> Bool {
        quiz.status == .published && !quiz.questions.isEmpty
    }
}
