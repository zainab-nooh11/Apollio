import Foundation
import Observation

@Observable
@MainActor
final class DiscoverChallengesViewModel {
    var search = ""
    var category = "All"
    var showJoinError = false
    private(set) var joinErrorMessage: String?
    private(set) var joiningChallengeID: String?

    private(set) var all: [Challenge] = []
    private(set) var allTournaments: [Tournament] = []
    private(set) var serverCategories: [String] = []
    private(set) var isLoading = true
    private(set) var loadFailed = false

    private let service: any PlayerChallengeService
    private let tournamentService: any TournamentService
    private let playerName: String

    init(
        service: any PlayerChallengeService,
        tournamentService: any TournamentService,
        playerName: String
    ) {
        self.service = service
        self.tournamentService = tournamentService
        self.playerName = playerName
    }

    var categories: [String] { ["All"] + serverCategories }

    /// Standalone challenges. Those of a listed tournament are joined from its own page. Hidden
    /// and unavailable tournaments aren't in `allTournaments`, so their challenges stay here.
    var results: [Challenge] {
        let inTournaments = Set(allTournaments.flatMap { $0.challenges.map(\.id) })
        return all.filter { challenge in
            !inTournaments.contains(challenge.id) &&
            (category == "All" || challenge.category == category) &&
            (search.isEmpty || challenge.title.localizedCaseInsensitiveContains(search))
        }
    }

    /// Unavailable tournaments are hidden from Discover, as required by the tournament rules.
    var tournamentResults: [Tournament] {
        allTournaments.filter { tournament in
            !tournament.isUnavailable &&
            (category == "All" || tournament.categoryName == category) &&
            (search.isEmpty || tournament.name.localizedCaseInsensitiveContains(search))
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

        // If this fails, keep the last list, so its challenges don't reappear on their own.
        if let loaded = try? await tournamentService.tournaments() {
            allTournaments = loaded.filter { !$0.isUnavailable }
        }
        isLoading = false
    }

    /// Discover is not allowed to open the room directly: the player must join first.
    func join(_ challenge: Challenge) async -> Challenge? {
        guard joiningChallengeID == nil else { return nil }
        joiningChallengeID = challenge.id
        defer { joiningChallengeID = nil }

        do {
            let joined = try await service.join(code: challenge.code, playerName: playerName)
            joinErrorMessage = nil
            return joined
        } catch let error as JoinError {
            joinErrorMessage = error.message
        } catch let error as ServiceError {
            joinErrorMessage = error.localizedDescription
        } catch {
            joinErrorMessage = "Couldn't join this challenge. Please try again."
        }

        showJoinError = true
        return nil
    }
}
