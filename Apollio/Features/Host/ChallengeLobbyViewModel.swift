//
//  ChallengeLobbyViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 12/12/2026.
//

import Foundation
import Observation

/// Challenge Lobby (Feature 3): listens to the challenge and its players while the screen is open,
/// and lets the host start once enough players are ready. The host doesn't play.
@Observable
final class ChallengeLobbyViewModel {
    private(set) var challenge: Challenge
    private(set) var players: [ChallengePlayer] = []
    private(set) var hasLoadedPlayers = false
    private(set) var errorMessage: String?
    private(set) var isStarting = false
    /// Deleted on another device while this lobby is open.
    private(set) var isDeleted = false
    /// Set when the challenge goes live (started here or on another device); the view opens the live screen.
    private(set) var startedChallenge: Challenge?
    /// Asks before starting when some players aren't ready.
    var confirmsStart = false

    /// The tournament challenge to finish before this one, or nil when this one can start.
    private(set) var challengeToFinishFirst: Int?
    /// Players find it on its tournament's page, not in the list of challenges.
    private(set) var isInPublicTournament = false

    private let service: any ChallengeService
    private let tournaments: any TournamentHostService

    init(challenge: Challenge, service: any ChallengeService, tournaments: any TournamentHostService) {
        self.challenge = challenge
        self.service = service
        self.tournaments = tournaments
    }

    // MARK: Display

    var joinedCount: Int { challenge.playerCount }
    var readyCount: Int { players.filter(\.isReady).count }
    var notReadyCount: Int { players.count - readyCount }

    /// "3/20"
    var playerCountText: String { "\(joinedCount)/\(challenge.maxPlayers)" }

    /// "2 ready", shown next to the count once players have joined.
    var readyText: String? { players.isEmpty ? nil : L("\(readyCount) ready") }

    /// At least 2 players are Ready, however many have joined (the rules check this too).
    var hasEnoughReadyPlayers: Bool { readyCount >= Challenge.minimumReadyPlayersToStart }
    var canStart: Bool {
        challenge.status == .waiting && hasEnoughReadyPlayers && challengeToFinishFirst == nil && !isStarting && !isDeleted
    }

    /// Shown under Start Challenge.
    var startHint: String {
        if let number = challengeToFinishFirst {
            return String(format: L("Finish challenge %d first. Tournament challenges are played in order."), number)
        }
        if !hasEnoughReadyPlayers {
            let missing = Challenge.minimumReadyPlayersToStart - readyCount
            return L("Waiting for \(missing) more player\(missing == 1 ? "" : "s") to be ready. At least \(Challenge.minimumReadyPlayersToStart) ready players are needed.")
        }
        if notReadyCount > 0 {
            return L("\(notReadyCount) player\(notReadyCount == 1 ? " isn't" : "s aren't") ready yet. You can still start.")
        }
        return L("Everyone is ready.")
    }

    /// "General Knowledge · 12 questions"
    var quizSummary: String {
        [challenge.quizTitle, challenge.questionCountText].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var visibilityText: String {
        if isInPublicTournament { return "Public · Players can find it in Discover Tournaments." }
        return challenge.visibility == .public
            ? "Public · Players can also find it in Discover."
            : "Private · Only players with this code can join."
    }

    var shareMessage: String {
        L("Join my Apollio challenge “\(challenge.name)” with the code \(challenge.displayCode).")
    }

    // MARK: Actions

    /// Listens until the screen closes (the view's task is cancelled).
    func listen() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.listenToChallenge() }
            group.addTask { await self.listenToPlayers() }
        }
    }

    private func listenToChallenge() async {
        do {
            for try await updated in service.updates(of: challenge.id) {
                challenge = updated
                if updated.status == .live, startedChallenge == nil { startedChallenge = updated }
            }
        } catch is CancellationError {
        } catch ServiceError.notFound {
            isDeleted = true
            errorMessage = "This challenge was deleted."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func listenToPlayers() async {
        do {
            for try await list in service.players(in: challenge.id) {
                players = list
                hasLoadedPlayers = true
            }
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Looks for an earlier unfinished challenge in the host's tournaments, public or hidden.
    /// Runs when the lobby opens (a failure is ignored) and again right before starting.
    func checkTournamentOrder() async throws {
        // Only public challenges can be in a tournament.
        guard challenge.visibility == .public else { return }
        let hosted = try await tournaments.tournaments(hostedBy: challenge.hostId)
        // Same rule as Discover: hidden and unavailable tournaments aren't listed there.
        isInPublicTournament = hosted.contains {
            $0.visibility == .public && !$0.isUnavailable && $0.includes(challengeId: challenge.id)
        }
        challengeToFinishFirst = hosted.lazy.compactMap { $0.unfinishedNumbers(before: self.challenge.id).first }.first
    }

    func requestStart() async {
        if notReadyCount > 0 {
            confirmsStart = true
        } else {
            await start()
        }
    }

    func start() async {
        guard canStart else { return }
        isStarting = true
        errorMessage = nil
        defer { isStarting = false }
        do {
            try await checkTournamentOrder()
        } catch {
            errorMessage = L("We couldn't check the tournament order, so the challenge wasn't started. Please try again.")
            return
        }
        guard challengeToFinishFirst == nil else { return }
        do {
            let readyIDs = players.filter(\.isReady).map(\.id)
            startedChallenge = try await service.start(challenge, readyPlayerIDs: readyIDs)
        } catch ServiceError.permissionDenied {
            // e.g. a ready player left or changed their mind just before Start.
            errorMessage = L("At least \(Challenge.minimumReadyPlayersToStart) players must be ready to start.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
