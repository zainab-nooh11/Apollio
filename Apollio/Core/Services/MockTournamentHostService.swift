//
//  MockTournamentHostService.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import Foundation

/// In-memory TournamentHostService for previews, and for running without GoogleService-Info.plist.
/// Pass the same ChallengeService the app uses, so a tournament shows its challenges' current status.
final class MockTournamentHostService: TournamentHostService {
    private let challenges: any ChallengeService
    /// Newest first.
    private var stored: [Tournament]

    init(challenges: any ChallengeService, tournaments: [Tournament] = Tournament.hostSamples) {
        self.challenges = challenges
        stored = tournaments
    }

    func newTournamentID() -> String { UUID().uuidString }

    func tournaments(hostedBy hostId: String) async throws -> [Tournament] {
        try await Task.sleep(for: .milliseconds(300))
        var hosted: [Tournament] = []
        for tournament in stored where tournament.hostId == hostId {
            hosted.append(try await refreshed(tournament))
        }
        return hosted
    }

    func tournament(id: String) async throws -> Tournament {
        guard let tournament = stored.first(where: { $0.id == id }) else { throw ServiceError.notFound }
        return try await refreshed(tournament)
    }

    func create(_ tournament: Tournament) async throws {
        try await Task.sleep(for: .milliseconds(300))
        guard tournament.hasValidChallenges, !stored.contains(where: { $0.id == tournament.id }) else {
            throw ServiceError.permissionDenied
        }
        stored.insert(tournament, at: 0)
    }

    func update(_ tournament: Tournament) async throws {
        try await Task.sleep(for: .milliseconds(300))
        guard let index = stored.firstIndex(where: { $0.id == tournament.id }) else { throw ServiceError.notFound }
        stored[index].name = tournament.name
        stored[index].visibility = tournament.visibility
    }

    func delete(_ tournament: Tournament) async throws {
        stored.removeAll { $0.id == tournament.id }
    }

    func updateHostName(_ name: String, hostedBy hostId: String) async throws {
        for index in stored.indices where stored[index].hostId == hostId { stored[index].hostName = name }
    }

    /// The tournament with its challenges as they are now. Deleted ones are skipped.
    private func refreshed(_ tournament: Tournament) async throws -> Tournament {
        var current: [Challenge] = []
        for challenge in tournament.challenges {
            if let latest = try await challenges.challenge(id: challenge.id) { current.append(latest) }
        }
        var tournament = tournament
        tournament.challenges = current
        return tournament
    }
}

extension Tournament {
    /// Sample data for previews and the mock service: one challenge finished, one to play.
    static let hostSamples: [Tournament] = [
        Tournament(id: "tour-heritage", name: "Heritage Cup", hostName: "Alex Kareem", categoryName: "Bahrain History",
                   challenges: ["ch-done", "ch-wait-2"].compactMap { id in Challenge.samples.first { $0.id == id } },
                   hostId: "player-001")
    ]
}
