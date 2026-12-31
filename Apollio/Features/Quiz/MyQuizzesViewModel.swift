//
//  MyQuizzesViewModel.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// Logic for Manage Your Quizzes (Feature 15): loads the user's own quizzes,
/// then searches, filters and sorts them on the device.
@Observable
final class MyQuizzesViewModel {
    /// Filter tabs. No "In Review" or "Rejected": quizzes need no approval (team decision).
    enum Filter: String, CaseIterable, Identifiable {
        case all, published, drafts, removed

        var id: Self { self }
        var title: String { rawValue.capitalized }
    }

    enum Sort: String, CaseIterable, Identifiable {
        case newest, oldest, title

        var id: Self { self }

        var title: String {
            switch self {
            case .newest: L("Newest first")
            case .oldest: L("Oldest first")
            case .title:  L("Title (A–Z)")
            }
        }
    }

    private let quizService: any QuizService
    private let ownerId: String

    var quizzes: [Quiz] = []
    var searchText = ""
    var filter: Filter = .all
    var sort: Sort = .newest

    var isLoading = false
    /// True after the first successful load, so the spinner only shows the first time.
    var hasLoaded = false
    var errorMessage: String? = nil

    init(quizService: any QuizService, ownerId: String, filter: Filter = .all) {
        self.quizService = quizService
        self.ownerId = ownerId
        self.filter = filter
    }

    /// The quizzes to show: search, then filter, then sort.
    var visibleQuizzes: [Quiz] {
        let search = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        let matching = quizzes.filter { quiz in
            let matchesSearch = search.isEmpty || quiz.title.localizedCaseInsensitiveContains(search)
            return matchesSearch && matches(filter, quiz)
        }

        switch sort {
        case .newest:
            return matching.sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
        case .oldest:
            return matching.sorted { ($0.updatedAt ?? .distantPast) < ($1.updatedAt ?? .distantPast) }
        case .title:
            return matching.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        }
    }

    private func matches(_ filter: Filter, _ quiz: Quiz) -> Bool {
        switch filter {
        case .all:       true
        case .published: quiz.status == .published
        case .drafts:    quiz.status == .draft
        case .removed:   quiz.status == .removed
        }
    }

    /// Title and message when the list is empty, depending on why.
    var emptyState: (title: String, message: String) {
        if quizzes.isEmpty {
            return ("No quizzes yet", "Create your first quiz and it will show up here.")
        }
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return ("No matches", L("No quiz title matches “\(searchText)”."))
        }
        switch filter {
        case .all:       return ("No quizzes yet", "Create your first quiz and it will show up here.")
        case .published: return ("Nothing published", "Quizzes you publish will show up here.")
        case .drafts:    return ("No drafts", "Quizzes you save as a draft will show up here.")
        case .removed:   return ("Nothing removed", "None of your quizzes were removed by an administrator.")
        }
    }

    /// Loads the user's quizzes from Firebase (drafts included).
    func load() async {
        if !hasLoaded { isLoading = true }
        errorMessage = nil
        do {
            quizzes = try await quizService.quizzes(ownedBy: ownerId)
            hasLoaded = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
