import Foundation
import Observation

/// Logic of the tournament screen: latest standings and join-first participation.
@Observable
@MainActor
final class TournamentDetailViewModel {
    private(set) var tournament: Tournament
    private(set) var errorMessage: String?
    private(set) var isJoining = false
    /// The player already has a place in the next challenge, e.g. the app closed in its waiting room.
    private var hasPlaceInNext = false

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
        guard !isHost, !isUnavailable, !isNextFull, let next = tournament.nextChallenge else { return false }
        return next.status == .waiting || next.status == .live
    }

    /// No places left in the next challenge. Players who already joined can still return to it.
    var isNextFull: Bool {
        guard let next = tournament.nextChallenge, next.status == .waiting else { return false }
        return next.playerCount >= next.maxPlayers && !hasPlaceInNext
    }

    var playButtonTitle: String {
        if isUnavailable { return "Tournament unavailable" }
        if isNextFull { return L("Challenge full") }
        guard let number = tournament.nextChallengeNumber else { return "Tournament finished" }
        return L("Play challenge \(number)")
    }

    /// Joins first; the returned challenge is the only one allowed to open ChallengeFlowView.
    func joinNextChallenge() async -> Challenge? {
        guard canPlayNext, !isJoining, let next = tournament.nextChallenge else { return nil }
        isJoining = true
        defer { isJoining = false }

        do {
            let joined = try await playerService.join(code: next.code, playerName: playerName)
            errorMessage = nil
            hasPlaceInNext = true
            return joined
        } catch JoinError.full {
            // Someone took the last place. The button shows it once the count is up to date.
            await refresh()
            if !isNextFull { errorMessage = JoinError.full.message }
        } catch let error as JoinError where error == .ended || error == .expired {
            // This page was out of date. Once refreshed, the button moves to the next challenge.
            await refresh()
            if tournament.nextChallenge?.id == next.id { errorMessage = error.message }
        } catch let error as JoinError {
            errorMessage = error.message
        } catch let error as ServiceError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "Couldn't join this tournament challenge. Please try again."
        }
        return nil
    }

    /// Follows the next challenge while the screen is open, so the button changes when it fills up,
    /// frees a place, starts or ends. Stops listening when the task is cancelled.
    func followNextChallenge() async {
        hasPlaceInNext = false
        guard !isHost, let id = tournament.nextChallenge?.id else { return }
        do {
            for try await updated in playerService.challengeUpdates(for: id) {
                if updated.status == .waiting, updated.playerCount >= updated.maxPlayers {
                    hasPlaceInNext = await hasJoined(id)
                }
                guard let index = tournament.challenges.firstIndex(where: { $0.id == id }) else { return }
                tournament.challenges[index] = updated
            }
        } catch {
            // Pull to refresh still works.
        }
    }

    private func hasJoined(_ challengeID: String) async -> Bool {
        do {
            for try await players in playerService.participantUpdates(for: challengeID) {
                return players.contains(where: \.isMe)
            }
        } catch {
            // Treated as not joined.
        }
        return false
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
