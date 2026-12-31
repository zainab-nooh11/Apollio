//
//  TournamentHostService.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import Foundation

/// Creating and managing tournaments, for the host. Players use Layal's `TournamentService`
/// (Features/Play). Both share the `Tournament` model, its leaderboard and its winner.
/// FirestoreTournamentHostService is the real one; MockTournamentHostService is for previews.
/// Errors are ServiceError.
protocol TournamentHostService: AnyObject {
    /// An ID for a new tournament. Nothing is saved until `create`.
    func newTournamentID() -> String
    /// Tournaments the user hosts, public and hidden, newest first.
    func tournaments(hostedBy hostId: String) async throws -> [Tournament]
    /// One tournament with its challenges' latest status and results.
    func tournament(id: String) async throws -> Tournament
    /// Saves a new tournament. Its challenges must pass `Tournament.canInclude` (the rules check it too).
    func create(_ tournament: Tournament) async throws
    /// Saves the name and visibility. The challenges and their order can't change.
    func update(_ tournament: Tournament) async throws
    /// Deletes the tournament only: its challenges and their results stay.
    func delete(_ tournament: Tournament) async throws
    /// Updates the host's name copied into their tournaments, after they rename themselves.
    func updateHostName(_ name: String, hostedBy hostId: String) async throws
}

// MARK: - Creating

extension Tournament {
    static let maximumNameLength = 50

    /// A new, unsaved tournament. `challenges` are in play order.
    init(id: String, name: String, visibility: ContentVisibility, challenges: [Challenge], host: AppUser) {
        self.init(id: id, name: name, hostName: host.fullName, categoryName: Self.categoryName(for: challenges),
                  challenges: challenges, hostId: host.id, visibility: visibility)
    }

    /// Only the host's public challenges that haven't started can be added.
    static func canInclude(_ challenge: Challenge, hostId: String) -> Bool {
        challenge.hostId == hostId && challenge.visibility == .public && challenge.status == .waiting
    }

    /// The challenges' category, or "Mixed" when they differ.
    static func categoryName(for challenges: [Challenge]) -> String {
        let names = Set(challenges.map(\.categoryName))
        return names.count == 1 ? names.first ?? "" : "Mixed"
    }

    /// Name field message, or nil when the name is valid.
    static func nameMessage(for value: String) -> String? {
        let name = InputValidator.trimmed(value)
        if name.isEmpty { return "Tournament name is required" }
        if name.count > maximumNameLength { return L("Use \(maximumNameLength) characters or fewer") }
        return nil
    }

    /// 2–3 different challenges that can all be added, each with a different quiz, so that no
    /// question is repeated. (The same quiz can be used in another tournament.)
    var hasValidChallenges: Bool {
        Self.challengeLimits.contains(challenges.count)
            && Set(challenges.map(\.id)).count == challenges.count
            && Set(challenges.map(\.quizId)).count == challenges.count
            && challenges.allSatisfy { Self.canInclude($0, hostId: hostId) }
    }
}
