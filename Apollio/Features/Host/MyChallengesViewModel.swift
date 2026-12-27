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
    private(set) var deletedMessage: String?
    var showsDeletedToast = false

    private let service: any ChallengeService
    private let hostId: String

    init(service: any ChallengeService, hostId: String, scope: Scope) {
        self.service = service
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
        case (.drafts, _):   "Draft challenges"
        case (.all, .all):   "All challenges"
        case (.all, .live):  "Live now"
        case (.all, let filter): filter.title
        }
    }

    /// "3 challenges", or for drafts "2 drafts · Not opened to players yet".
    var subtitle: String? {
        guard hasLoaded else { return nil }
        let count = visibleChallenges.count
        switch scope {
        case .drafts: return "\(count) draft\(count == 1 ? "" : "s") · Not opened to players yet"
        case .all:    return "\(count) challenge\(count == 1 ? "" : "s")"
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
            "“\(challenge.name)” will close for everyone in the lobby and its code will stop working. The quiz isn't affected."
        case .live:
            "“\(challenge.name)” will stop for everyone and no results will be saved. To keep the results, open it and tap End Challenge instead."
        default:
            "“\(challenge.name)” will be deleted. The quiz isn't affected."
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

    /// Deletes the challenge and everything in it. Errors show in the banner above the list.
    func delete(_ challenge: Challenge) async {
        challengeToDelete = nil
        guard !isDeleting else { return }
        errorMessage = nil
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
