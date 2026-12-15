//
//  AdminCategoriesViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminCategoriesViewModel {
    private(set) var categories: [ManagedCategory] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    private let service: any AdminContentService

    init(service: any AdminContentService) {
        self.service = service
    }

    func load() async {
        isLoading = categories.isEmpty
        defer { isLoading = false }

        do {
            categories = try await service.fetchCategories()
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }
}
