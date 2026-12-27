
import Foundation

/// Operations required by the Play tab to display real tournaments.
protocol TournamentService: Sendable {

    /// Current signed-in player's Firebase UID.
    var playerID: String { get }

    /// Loads public tournaments from the data source.
    func tournaments() async throws -> [Tournament]

    /// Reloads one tournament and its latest challenge results.
    func tournament(id: String) async throws -> Tournament
}

/// Used when Firebase is unavailable.
/// It never returns sample or fabricated tournaments.
struct OfflineTournamentService: TournamentService {

    var playerID: String { "" }

    func tournaments() async throws -> [Tournament] {
        return []
    }

    func tournament(id: String) async throws -> Tournament {
        throw ServiceError.notFound
    }
}
