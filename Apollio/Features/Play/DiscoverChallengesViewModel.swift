import Foundation
import Observation

/// Logic of the "Discover challenges" tab: loading, search and category filter.
@Observable
@MainActor
final class DiscoverChallengesViewModel {
    var search = ""
    var category = "All"

    private(set) var all: [Challenge] = []
    private(set) var serverCategories: [String] = []
    private(set) var isLoading = true
    private(set) var loadFailed = false

    private let service: any PlayService

    init(service: any PlayService) { self.service = service }

    /// "All" is a filter option, not data, so the view model adds it before the server categories.
    var categories: [String] { ["All"] + serverCategories }

    /// Challenges after applying the category chip and the search text.
    var results: [Challenge] {
        all.filter { challenge in
            (category == "All" || challenge.category == category) &&
            (search.isEmpty || challenge.title.localizedCaseInsensitiveContains(search))
        }
    }

    func load() async {
        isLoading = true
        loadFailed = false
        do {
            all = try await service.challenges()
            serverCategories = try await service.categories()
        } catch is CancellationError {
            // The view went away while loading: keep whatever we already have.
        } catch {
            loadFailed = true
        }
        isLoading = false
    }
}
