
import Foundation
import Observation

@Observable
@MainActor
final class DiscoverChallengesViewModel {
    var search = ""
    var category = "All"

    private(set) var all: [Challenge] = []
    private(set) var serverCategories: [String] = []
    private(set) var isLoading = true
    private(set) var loadFailed = false

    private let service: any PlayerChallengeService

    init(service: any PlayerChallengeService) {
        self.service = service
    }

    var categories: [String] {
        ["All"] + serverCategories
    }

    var results: [Challenge] {
        all.filter { challenge in
            (category == "All" || challenge.category == category) &&
            (search.isEmpty ||
             challenge.title.localizedCaseInsensitiveContains(search))
        }
    }

    func load() async {
        isLoading = true
        loadFailed = false

        do {
            async let challenges = service.discoverChallenges()
            async let categories = service.categories()

            all = try await challenges
            serverCategories = try await categories
        } catch is CancellationError {
            // The screen was closed.
        } catch {
            loadFailed = true
        }

        isLoading = false
    }
}
