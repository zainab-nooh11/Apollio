//
//  PlayHistoryViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation
import Observation

/// Adds new results to the player's progress and loads their history. Used by Home and Profile.
@Observable
final class PlayHistoryViewModel {
    /// Newest first. Nil until loaded.
    private(set) var plays: [PlayRecord]?
    private(set) var errorMessage: String?

    private let limit: Int

    init(limit: Int) {
        self.limit = limit
    }

    /// Called each time the screen appears. Returns a message to show when something was earned.
    func load(session: SessionManager, service: any ProgressService) async -> String? {
        guard let user = session.currentUser else { return nil }
        do {
            var latest = user
            if let updated = try await service.claimResults(for: user), updated.id == session.currentUser?.id {
                latest.takeProgress(from: updated)
                session.showProgress(from: updated)
            }
            plays = try await service.plays(userId: user.id, limit: limit)
            errorMessage = nil
            // If this fails, the badges keep what was loaded before and the history still shows.
            if let bahrain = try? await service.bahrainProgress(for: latest) {
                latest.bahrain = bahrain
                session.showProgress(from: latest)
            }
            return Self.message(from: user, to: latest)
        } catch {
            // Cancelled when the screen closes while loading: nothing to show.
            if !Task.isCancelled { errorMessage = "Couldn't load your recent plays. Please try again." }
            return nil
        }
    }

    /// "New badge: First Laurel", "Level 3 reached!" or "+60 XP earned".
    static func message(from old: AppUser, to new: AppUser) -> String? {
        // The Bahrain count was just loaded for the first time: those badges aren't news.
        var old = old
        old.bahrain = old.bahrain ?? new.bahrain
        if let badge = Achievement.earned(by: new).last(where: { !$0.isEarned(by: old) }) {
            return String(format: L("New badge: %@"), L(badge.title))
        }
        if new.level > old.level { return L("Level \(new.level) reached!") }
        return new.xp > old.xp ? L("+\(new.xp - old.xp) XP earned") : nil
    }
}
