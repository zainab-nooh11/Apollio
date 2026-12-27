import Foundation
import Observation

/// Logic of the tournament screen: latest standings and join-first participation.
@Observable
@MainActor
final class TournamentDetailViewModel {
    private(set) var tournament: Tournament
    private(set) var errorMessage: String?
    private(set) var isJoining = false

    private let service: any TournamentService
    private let playerService: any PlayerChallengeService
    private let playerName: String

    init(
        tournament: Tournament,
        service: any TournamentService,
        playerService: any PlayerChallengeService,
        playerName: String
    ) {
        self.tournament = tournament
        self.service = service
        self.playerService = playerService
        self.playerName = playerName
    }

    var playerID: String { service.playerID }
    var isHost: Bool { !tournament.hostId.isEmpty && tournament.hostId == playerID }
    var isUnavailable: Bool { tournament.isUnavailable }

    var canPlayNext: Bool {
        guard !isHost, !isUnavailable, let next = tournament.nextChallenge else { return false }
        return next.status == .waiting || next.status == .live
    }

    var playButtonTitle: String {
        if isUnavailable { return "Tournament unavailable" }
        guard let number = tournament.nextChallengeNumber else { return "Tournament finished" }
        return "Play challenge \(number)"
    }

    /// Joins first; the returned challenge is the only one allowed to open ChallengeFlowView.
    func joinNextChallenge() async -> Challenge? {
        guard canPlayNext, !isJoining, let next = tournament.nextChallenge else { return nil }
        isJoining = true
        defer { isJoining = false }

        do {
            let joined = try await playerService.join(code: next.code, playerName: playerName)
            errorMessage = nil
            return joined
        } catch let error as JoinError {
            errorMessage = error.message
        } catch let error as ServiceError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "Couldn't join this tournament challenge. Please try again."
        }
        return nil
    }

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
