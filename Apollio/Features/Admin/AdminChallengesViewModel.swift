//
//  AdminChallengesViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminChallengesViewModel {
    var searchText = ""
    var filter: ChallengeFilter = .all

    private(set) var challenges: [ManagedChallenge] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    private let service: any AdminContentService

    init(service: any AdminContentService) {
        self.service = service
    }

    /// Challenges after the filter segment and the search box are applied.
    var visibleChallenges: [ManagedChallenge] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return challenges.filter { challenge in
            guard filter.includes(challenge.state) else { return false }
            guard !query.isEmpty else { return true }
            return challenge.name.localizedCaseInsensitiveContains(query)
                || challenge.quizTitle.localizedCaseInsensitiveContains(query)
                || challenge.hostName.localizedCaseInsensitiveContains(query)
        }
    }

    func load() async {
        isLoading = challenges.isEmpty
        defer { isLoading = false }

        do {
            challenges = try await service.fetchChallenges()
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }
}
