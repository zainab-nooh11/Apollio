import Foundation
import Observation

@Observable
@MainActor
final class DiscoverChallengesViewModel {
    var search = ""
    var category = "All"

    private(set) var all: [Challenge] = []
    private(set) var allTournaments: [Tournament] = []
    private(set) var serverCategories: [String] = []
    private(set) var isLoading = true
    private(set) var loadFailed = false

    private let service: any PlayerChallengeService
    private let tournamentService: any TournamentService

    init(service: any PlayerChallengeService,
         tournamentService: any TournamentService) {
        self.service = service
        self.tournamentService = tournamentService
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

    /// Tournaments use the same search text and category chip as the challenges.
    var tournamentResults: [Tournament] {
        allTournaments.filter { tournament in
            (category == "All" || tournament.categoryName == category) &&
            (search.isEmpty ||
             tournament.name.localizedCaseInsensitiveContains(search))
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

        // Tournaments are an extra: if they can't load, the challenges still show.
        allTournaments = (try? await tournamentService.tournaments()) ?? []

        isLoading = false
    }
}
