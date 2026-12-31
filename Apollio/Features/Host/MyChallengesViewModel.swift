//
//  MyChallengesViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation
import Observation

@Observable
final class MyChallengesViewModel {
    /// All challenges, or drafts only (the "Drafts" screen).
    enum Scope { case all, drafts }

    /// Figma: All / Live / Waiting / Completed switch. "All" includes drafts.
    enum Filter: String, CaseIterable, Identifiable {
        case all, live, waiting, completed
        var id: Self { self }
        var title: String { rawValue.capitalized }
    }

    let scope: Scope
    var filter: Filter = .all
    private(set) var challenges: [Challenge] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    /// Shown in a confirmation dialog before deleting.
    var challengeToDelete: Challenge?
    private(set) var isDeleting = false
    /// Looking for a tournament that uses the challenge, before deleting.
    private(set) var isCheckingTournaments = false
    /// The tournament that stops a challenge from being deleted. Shown in an alert.
    var blockingTournament: Tournament?
    private(set) var blockedChallengeName = ""
    private(set) var deletedMessage: String?
    var showsDeletedToast = false

    private let service: any ChallengeService
    private let tournaments: any TournamentHostService
    private let hostId: String

    init(service: any ChallengeService, tournaments: any TournamentHostService, hostId: String, scope: Scope) {
        self.service = service
        self.tournaments = tournaments
        self.hostId = hostId
        self.scope = scope
    }

    var visibleChallenges: [Challenge] {
        switch (scope, filter) {
        case (.drafts, _):     drafts
        case (.all, .all):     challenges
        case (.all, .live):    challenges.filter { $0.status == .live }
        case (.all, .waiting): challenges.filter { $0.status == .waiting }
        case (.all, .completed): challenges.filter { $0.status == .completed }
        }
    }

    var drafts: [Challenge] { challenges.filter { $0.status == .draft } }

    /// Short titles, so the large title fits one line on every iPhone.
    var title: String {
        switch (scope, filter) {
        case (.drafts, _):   L("Draft challenges")
        case (.all, .all):   L("All challenges")
        case (.all, .live):  L("Live now")
        case (.all, let filter): filter.title
        }
    }

    /// "3 challenges", or for drafts "2 drafts · Not opened to players yet".
    var subtitle: String? {
        guard hasLoaded else { return nil }
        let count = visibleChallenges.count
        switch scope {
        case .drafts: return L("\(count) draft\(count == 1 ? "" : "s") · Not opened to players yet")
        case .all:    return L("\(count) challenge\(count == 1 ? "" : "s")")
        }
    }

    /// Empty-state wording for the current filter.
    var emptyState: (title: String, message: String, showsCreate: Bool) {
        switch (scope, filter) {
        case (.drafts, _):
            ("No drafts", "Challenges you save as drafts appear here.", true)
        case (.all, .all):
            ("No challenges yet", "Choose a quiz and create your first live room.", true)
        case (.all, .completed):
            ("No completed challenges", "Results appear here once a challenge ends.", false)
        case (.all, let filter):
            ("No \(filter.rawValue) challenges", "Challenges that are \(filter.rawValue) appear here.", false)
        }
    }

    /// Drafts, waiting and live challenges, with or without players (Firestore rules).
    func canDelete(_ challenge: Challenge) -> Bool {
        Challenge.deletableStatuses.contains(challenge.status)
    }

    /// Shown in the confirmation: what deleting means for this challenge.
    func deleteWarning(for challenge: Challenge) -> String {
        switch challenge.status {
        case .waiting:
            L("“\(challenge.name)” will close for everyone in the lobby and its code will stop working. The quiz isn't affected.")
        case .live:
            L("“\(challenge.name)” will stop for everyone and no results will be saved. To keep the results, open it and tap End Challenge instead.")
        default:
            L("“\(challenge.name)” will be deleted. The quiz isn't affected.")
        }
    }

    func load() async {
        if !hasLoaded { isLoading = true }
        defer { isLoading = false }
        do {
            challenges = try await service.challenges(hostedBy: hostId)
            errorMessage = nil
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Asks for confirmation, or explains that the challenge is in a tournament.
    func requestDelete(_ challenge: Challenge) async {
        guard !isDeleting, !isCheckingTournaments else { return }
        errorMessage = nil
        if await isFreeToDelete(challenge) { challengeToDelete = challenge }
    }

    var blockedMessage: String {
        L("“\(blockedChallengeName)” is part of the tournament “\(blockingTournament?.name ?? "")”, and its points count towards the overall leaderboard. Delete the tournament first, then you can delete this challenge.")
    }

    /// False when a tournament still uses the challenge, or when that couldn't be checked.
    /// The rules can't check this, so it's looked up again right before deleting.
    private func isFreeToDelete(_ challenge: Challenge) async -> Bool {
        // Only public challenges with an open lobby can be added to a tournament.
        guard challenge.visibility == .public, challenge.status != .draft else { return true }
        isCheckingTournaments = true
        defer { isCheckingTournaments = false }
        do {
            let hosted = try await tournaments.tournaments(hostedBy: hostId)
            let blocking = hosted.first { tournament in
                !tournament.isUnavailable && tournament.challenges.contains { $0.id == challenge.id }
            }
            guard let blocking else { return true }
            blockedChallengeName = challenge.name
            blockingTournament = blocking
        } catch is CancellationError {
        } catch {
            errorMessage = L("We couldn't check whether this challenge is in a tournament, so it wasn't deleted. \(error.localizedDescription)")
        }
        return false
    }

    /// Deletes the challenge and everything in it. Errors show in the banner above the list.
    func delete(_ challenge: Challenge) async {
        challengeToDelete = nil
        guard !isDeleting else { return }
        errorMessage = nil
        guard await isFreeToDelete(challenge) else { return }
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await service.delete(challenge)
            challenges.removeAll { $0.id == challenge.id }
            deletedMessage = "Challenge deleted"
            showsDeletedToast = true
        } catch {
            // It may have changed since the list loaded (e.g. it just finished): show its current status.
            await load()
            errorMessage = error.localizedDescription
        }
    }
}
