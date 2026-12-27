//
//  ManageTournamentViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import Foundation
import Observation

/// Manage Tournament: which challenge to run next, the overall leaderboard, and editing or deleting.
@Observable
final class ManageTournamentViewModel {
    private(set) var tournament: Tournament
    private(set) var errorMessage: String?
    /// Deleted on another device.
    private(set) var isMissing = false
    private(set) var isPublishing = false
    private(set) var isDeleting = false
    var confirmsDelete = false

    // MARK: Edit sheet
    var showsEdit = false
    var editName = "" {
        didSet {
            guard editName != oldValue else { return }
            if editNameError != nil { editNameError = Tournament.nameMessage(for: editName) }
        }
    }
    var editVisibility: ContentVisibility = .public
    /// Asks before hiding a public tournament from players.
    var confirmsHide = false
    private(set) var editNameError: String?
    private(set) var editError: String?
    private(set) var isSaving = false

    private let service: any TournamentHostService

    init(tournament: Tournament, service: any TournamentHostService) {
        self.tournament = tournament
        self.service = service
    }

    // MARK: Display

    var isBusy: Bool { isPublishing || isDeleting || isSaving }

    /// The challenge to run now and what to do, or nil once the tournament is finished.
    var nextStep: (challenge: Challenge, eyebrow: String, hint: String, buttonTitle: String)? {
        guard let challenge = tournament.currentChallenge, let number = tournament.number(of: challenge) else { return nil }
        let place = "CHALLENGE \(number) OF \(tournament.challengeCount)"
        if challenge.status == .live {
            return (challenge, "LIVE NOW · \(place)", "This challenge is being played.", "Return to Live Challenge")
        }
        return (challenge, "START NEXT · \(place)",
                "Players join this challenge's lobby. Start it once at least \(Challenge.minimumReadyPlayersToStart) are ready.",
                "Open Lobby")
    }

    /// An administrator removed a challenge, but enough are left to go on.
    var hasRemovedChallenge: Bool {
        !tournament.isUnavailable && tournament.challenges.contains { $0.status == .removed }
    }

    /// Finished and live challenges open; a waiting one only when it's next, to keep the order clear.
    /// Once the tournament is unavailable, those left are normal challenges.
    func canOpen(_ challenge: Challenge) -> Bool {
        switch challenge.status {
        case .completed, .live: true
        case .waiting:          tournament.isUnavailable || challenge.id == tournament.currentChallenge?.id
        case .draft, .removed:  false
        }
    }

    /// "Play after challenge 1", or nil when the status says enough.
    func orderHint(for challenge: Challenge) -> String? {
        guard !tournament.isUnavailable, challenge.status == .waiting, let number = tournament.number(of: challenge) else { return nil }
        if challenge.id == tournament.currentChallenge?.id { return "Up next" }
        return number > 1 ? "After challenge \(number - 1)" : nil
    }

    var leaderboardTitle: String { tournament.isComplete ? "Final leaderboard" : "Overall leaderboard" }

    // MARK: Actions

    func load() async {
        do {
            tournament = try await service.tournament(id: tournament.id)
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch ServiceError.notFound {
            isMissing = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Shows a hidden tournament in Discover. Returns true once it's saved.
    func publish() async -> Bool {
        guard !isBusy else { return false }
        errorMessage = nil
        isPublishing = true
        defer { isPublishing = false }
        do {
            try await save(name: tournament.name, visibility: .public)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func startEditing() {
        editName = tournament.name
        editVisibility = tournament.visibility
        editNameError = nil
        editError = nil
        showsEdit = true
    }

    /// Validates, asks before hiding, otherwise saves. Returns true once it's saved.
    func requestSave() async -> Bool {
        editNameError = Tournament.nameMessage(for: editName)
        guard editNameError == nil else { return false }
        if tournament.visibility == .public, editVisibility == .private {
            confirmsHide = true
            return false
        }
        return await saveEdits()
    }

    func saveEdits() async -> Bool {
        guard !isBusy else { return false }
        editError = nil
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(name: InputValidator.trimmed(editName), visibility: editVisibility)
            showsEdit = false
            return true
        } catch {
            editError = error.localizedDescription
            return false
        }
    }

    /// Deletes the tournament; its challenges stay. Returns true once it's deleted.
    func delete() async -> Bool {
        guard !isBusy else { return false }
        errorMessage = nil
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await service.delete(tournament)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func save(name: String, visibility: ContentVisibility) async throws {
        var updated = tournament
        updated.name = name
        updated.visibility = visibility
        try await service.update(updated)
        // Only these fields: the challenges may have been refreshed while saving.
        tournament.name = name
        tournament.visibility = visibility
    }
}
