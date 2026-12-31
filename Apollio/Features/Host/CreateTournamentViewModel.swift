//
//  CreateTournamentViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import Foundation
import Observation

/// Create Tournament: a name, a visibility, and 2–3 of the host's public, waiting
/// challenges in play order, each with a different quiz. Challenges can be created from here too.
@Observable
final class CreateTournamentViewModel {
    /// Only real edits react. A field showing an error is re-checked as the user types.
    var name = "" {
        didSet {
            guard name != oldValue else { return }
            if nameError != nil { nameError = Tournament.nameMessage(for: name) }
        }
    }
    var visibility: ContentVisibility = .public
    /// Asks before creating, because the challenges and their order can't change afterwards.
    var confirmsCreate = false

    /// Challenges that can be added: public, waiting, and not in another tournament.
    private(set) var challenges: [Challenge] = []
    /// In play order (the order they were tapped).
    private(set) var selectedIDs: [String] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var loadError: String?
    private(set) var nameError: String?
    private(set) var selectionError: String?
    private(set) var errorMessage: String?
    private(set) var isCreating = false

    private let service: any TournamentHostService
    private let challengeService: any ChallengeService
    private let host: AppUser
    private let tournamentID: String
    /// Goes up when a challenge is added, so a load that started before it doesn't remove it.
    private var additions = 0

    init(service: any TournamentHostService, challengeService: any ChallengeService, host: AppUser) {
        self.service = service
        self.challengeService = challengeService
        self.host = host
        tournamentID = service.newTournamentID()
    }

    // MARK: Display

    /// Hidden once the tournament is full.
    var canCreateChallenge: Bool { selectedIDs.count < Tournament.challengeLimits.upperBound }

    var usedQuizIDs: Set<String> { Set(selectedChallenges.map(\.quizId)) }

    var selectedChallenges: [Challenge] {
        selectedIDs.compactMap { id in challenges.first { $0.id == id } }
    }

    /// The chosen ones first, in play order (1, 2, 3), then the rest as they were.
    var orderedChallenges: [Challenge] {
        selectedChallenges + challenges.filter { !selectedIDs.contains($0.id) }
    }

    /// 1-based play order, or nil when not chosen.
    func position(of challenge: Challenge) -> Int? {
        selectedIDs.firstIndex(of: challenge.id).map { $0 + 1 }
    }

    /// Why this challenge can't be chosen now, or nil when it can. A chosen one can always be removed.
    func disabledReason(for challenge: Challenge) -> String? {
        if selectedIDs.contains(challenge.id) { return nil }
        if let index = selectedChallenges.firstIndex(where: { $0.quizId == challenge.quizId }) {
            return String(format: L("Uses the same quiz as challenge %d"), index + 1)
        }
        if selectedIDs.count >= Tournament.challengeLimits.upperBound {
            return L("You've already chosen \(Tournament.challengeLimits.upperBound) challenges")
        }
        return nil
    }

    func canToggle(_ challenge: Challenge) -> Bool {
        disabledReason(for: challenge) == nil
    }

    /// Shown in the confirmation: "1. Forts of Bahrain" on its own line, and so on.
    var orderText: String {
        selectedChallenges.enumerated().map { "\($0 + 1). \($1.name)" }.joined(separator: "\n")
    }

    // MARK: Actions

    func load() async {
        if !hasLoaded { isLoading = true }
        defer { isLoading = false }
        let additionsAtStart = additions
        do {
            let hosted = try await challengeService.challenges(hostedBy: host.id)
            // Challenges left over from an unavailable tournament can be used again.
            let tournaments = try await service.tournaments(hostedBy: host.id).filter { !$0.isUnavailable }
            let used = Set(tournaments.flatMap { $0.challenges.map(\.id) })
            guard additions == additionsAtStart else { return }
            challenges = hosted.filter { Tournament.canInclude($0, hostId: host.id) && !used.contains($0.id) }
            // One that started or was deleted since can't stay chosen.
            selectedIDs.removeAll { id in !challenges.contains { $0.id == id } }
            loadError = nil
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
            loadError = error.localizedDescription
        }
    }

    /// Adds and chooses a challenge just created from this screen. It takes the next place in the order.
    func add(_ challenge: Challenge) {
        additions += 1
        if !challenges.contains(where: { $0.id == challenge.id }) { challenges.insert(challenge, at: 0) }
        if !selectedIDs.contains(challenge.id), canToggle(challenge) { selectedIDs.append(challenge.id) }
        if selectionError != nil { selectionError = selectionMessage }
        errorMessage = nil
    }

    func toggle(_ challenge: Challenge) {
        guard !isCreating, canToggle(challenge) else { return }
        if let index = selectedIDs.firstIndex(of: challenge.id) {
            selectedIDs.remove(at: index)
        } else {
            selectedIDs.append(challenge.id)
        }
        if selectionError != nil { selectionError = selectionMessage }
    }

    private var selectionMessage: String? {
        selectedIDs.count < Tournament.challengeLimits.lowerBound
            ? L("Choose at least \(Tournament.challengeLimits.lowerBound) challenges") : nil
    }

    /// Validates the form, then asks for confirmation.
    func requestCreate() {
        errorMessage = nil
        nameError = Tournament.nameMessage(for: name)
        selectionError = selectionMessage
        confirmsCreate = nameError == nil && selectionError == nil
    }

    /// Returns the saved tournament, or nil when saving failed.
    func create() async -> Tournament? {
        guard !isCreating else { return nil }
        let tournament = Tournament(id: tournamentID, name: InputValidator.trimmed(name), visibility: visibility,
                                    challenges: selectedChallenges, host: host)
        errorMessage = nil
        isCreating = true
        defer { isCreating = false }
        do {
            try await service.create(tournament)
            return tournament
        } catch ServiceError.permissionDenied {
            // e.g. one started on another device while this screen was open.
            await load()
            errorMessage = "The tournament couldn't be created. A challenge may have started or changed. Check your choices and try again."
        } catch {
            errorMessage = error.localizedDescription
        }
        return nil
    }
}
