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

    /// Drafts and challenges nobody has joined can be deleted (Firestore rules).
    func canDelete(_ challenge: Challenge) -> Bool {
        challenge.playerCount == 0 && [.draft, .waiting].contains(challenge.status)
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

    /// Deletes the challenge and its join code. Errors show in the banner above the list.
    func delete(_ challenge: Challenge) async {
        challengeToDelete = nil
        errorMessage = nil
        do {
            try await service.delete(challenge)
            challenges.removeAll { $0.id == challenge.id }
            deletedMessage = "Challenge deleted"
            showsDeletedToast = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
