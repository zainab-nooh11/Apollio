//
//  AdminUsersViewModel.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminUsersViewModel {
    var searchText = ""
    var filter: UserFilter = .all

    private(set) var users: [ManagedUser] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    private let service: any AdminContentService

    init(service: any AdminContentService) {
        self.service = service
    }

    /// Users after the filter segment and the search box are applied.
    var visibleUsers: [ManagedUser] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return users.filter { user in
            guard filter.includes(user.status) else { return false }
            guard !query.isEmpty else { return true }
            return user.name.localizedCaseInsensitiveContains(query)
                || user.email.localizedCaseInsensitiveContains(query)
                || user.username.localizedCaseInsensitiveContains(query)
        }
    }

    func load() async {
        isLoading = users.isEmpty
        defer { isLoading = false }

        do {
            users = try await service.fetchUsers()
            loadFailed = false
        } catch is CancellationError {
            // View went away or was refreshed again – keep what we have.
        } catch {
            loadFailed = true
        }
    }
}
