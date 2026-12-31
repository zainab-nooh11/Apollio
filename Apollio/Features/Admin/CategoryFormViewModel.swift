//
//  CategoryFormViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//


import Foundation
import Observation

@Observable
@MainActor
final class CategoryFormViewModel {
    // Input
    var name = ""
    var descriptionText = ""
    var isVisibleToCreators = true

    // State
    var nameError: String?
    private(set) var category: ManagedCategory?
    private(set) var isWorking = false
    private(set) var loadFailed = false
    private(set) var actionError: String?
    var isConfirmingDelete = false
    /// Becomes true after saving or deleting (the view then goes back to the list).
    private(set) var didFinish = false

    /// nil = adding a new category, otherwise editing that category.
    let categoryID: String?
    private let service: any AdminContentService
    private var hasLoaded = false

    init(categoryID: String?, service: any AdminContentService) {
        self.categoryID = categoryID
        self.service = service
    }

    var isEditing: Bool { categoryID != nil }
    var screenTitle: String { isEditing ? "Edit Category" : "Add Category" }

    /// "9 quizzes use it. Move them to another category first or they will get deleted."
    var deleteNote: String {
        guard let quizCount = category?.quizCount, quizCount > 0 else {
            return L("No quizzes use this category.")
        }
        let quizzes = "\(quizCount) quiz\(quizCount == 1 ? "" : "zes")"
        return L("\(quizzes) use\(quizCount == 1 ? "s" : "") it. Move \(quizCount == 1 ? "it" : "them") to another category first or \(quizCount == 1 ? "it" : "they") will get deleted.")
    }

    // MARK: Loading (edit mode fills the form once)

    func load() async {
        guard let categoryID, !hasLoaded else { return }
        do {
            let loaded = try await service.fetchCategory(id: categoryID)
            category = loaded
            name = loaded.name
            descriptionText = loaded.descriptionText
            isVisibleToCreators = loaded.isVisibleToCreators
            hasLoaded = true
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    // MARK: Save

    func save() async {
        guard !isWorking else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            nameError = L("Category name is required")
            return
        }

        isWorking = true
        defer { isWorking = false }

        do {
            var updated: ManagedCategory
            if let categoryID {
                // Take the newest copy first, so the usage numbers stay correct.
                updated = try await service.fetchCategory(id: categoryID)
            } else {
                updated = ManagedCategory(
                    id: UUID().uuidString, name: "", descriptionText: "",
                    isVisibleToCreators: true, quizCount: 0, liveChallengeCount: 0
                )
            }
            updated.name = trimmedName
            updated.descriptionText = descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.isVisibleToCreators = isVisibleToCreators

            try await service.saveCategory(updated)
            didFinish = true
        } catch AdminContentError.duplicateName {
            nameError = AdminContentError.duplicateName.errorDescription
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    // MARK: Delete

    func deleteCategory() async {
        guard let categoryID, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await service.deleteCategory(id: categoryID)
            didFinish = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
