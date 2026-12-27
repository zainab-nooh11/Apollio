import Foundation
import Observation

/// Logic of the tournament screen: loads the latest standings after each challenge.
@Observable
@MainActor
final class TournamentDetailViewModel {
    private(set) var tournament: Tournament
    private(set) var errorMessage: String?

    private let service: any TournamentService

    init(tournament: Tournament, service: any TournamentService) {
        self.tournament = tournament
        self.service = service
    }

    /// The current player's UID, to highlight their rows.
    var playerID: String { service.playerID }

    /// The next challenge can be joined only when the host opened it.
    var canPlayNext: Bool {
        guard let next = tournament.nextChallenge else { return false }
        return next.status == .waiting || next.status == .live
    }

    /// "Play challenge 2".
    var playButtonTitle: String {
        guard let number = tournament.nextChallengeNumber else { return "Tournament finished" }
        return "Play challenge \(number)"
    }

    /// Reloads the tournament (called when the screen opens, after a challenge, and on pull to refresh).
    func refresh() async {
        do {
            tournament = try await service.tournament(id: tournament.id)
            errorMessage = nil
        } catch is CancellationError {
            // The screen was closed.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
