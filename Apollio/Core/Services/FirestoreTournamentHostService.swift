//
//  FirestoreTournamentHostService.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import Foundation
import FirebaseFirestore

/// TournamentHostService backed by Firestore: tournaments/{id}, which links challenges by ID.
/// The challenges are read through ChallengeService. Lists are sorted in the app, so no index is needed.
final class FirestoreTournamentHostService: TournamentHostService {
    private let db = Firestore.firestore()
    private let challenges: any ChallengeService
    private var collection: CollectionReference { db.collection("tournaments") }

    init(challenges: any ChallengeService) {
        self.challenges = challenges
    }

    func newTournamentID() -> String {
        collection.document().documentID
    }

    func tournaments(hostedBy hostId: String) async throws -> [Tournament] {
        let documents = try await ServiceError.wrap {
            let snapshot = try await collection.whereField("hostId", isEqualTo: hostId).getDocuments()
            return FirestoreCoding.decodeAll(TournamentRecord.self, from: snapshot)
                .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
        }
        guard !documents.isEmpty else { return [] }
        // Every linked challenge is the host's own, so one query finds them all.
        let hosted = try await challenges.challenges(hostedBy: hostId)
        let challengesByID = Dictionary(uniqueKeysWithValues: hosted.map { ($0.id, $0) })
        return documents.map { $0.tournament(with: $0.challengeIds.compactMap { challengesByID[$0] }) }
    }

    func tournament(id: String) async throws -> Tournament {
        let document = try await ServiceError.wrap {
            try FirestoreCoding.decode(TournamentRecord.self, from: try await collection.document(id).getDocument())
        }
        guard let document else { throw ServiceError.notFound }
        var linked: [Challenge] = []
        for challengeId in document.challengeIds {
            // A deleted challenge is skipped, so the rest of the tournament still opens.
            if let challenge = try await challenges.challenge(id: challengeId) { linked.append(challenge) }
        }
        return document.tournament(with: linked)
    }

    func create(_ tournament: Tournament) async throws {
        guard tournament.hasValidChallenges else { throw ServiceError.permissionDenied }
        try await ServiceError.wrap {
            try await collection.document(tournament.id).setData([
                "name": tournament.name,
                "hostId": tournament.hostId,
                "hostName": tournament.hostName,
                "categoryName": tournament.categoryName,
                "visibility": tournament.visibility.rawValue,
                "challengeIds": tournament.challenges.map(\.id),
                "createdAt": FieldValue.serverTimestamp()
            ])
        }
    }

    func update(_ tournament: Tournament) async throws {
        try await ServiceError.wrap {
            try await collection.document(tournament.id).updateData([
                "name": tournament.name,
                "visibility": tournament.visibility.rawValue
            ])
        }
    }

    func delete(_ tournament: Tournament) async throws {
        try await ServiceError.wrap {
            try await collection.document(tournament.id).delete()
        }
    }

    func updateHostName(_ name: String, hostedBy hostId: String) async throws {
        try await ServiceError.wrap {
            let hosted = try await collection.whereField("hostId", isEqualTo: hostId).getDocuments(source: .server).documents
            let outdated = hosted.filter { $0.get("hostName") as? String != name }
            try await FirestoreCoding.update(outdated.map(\.reference), with: ["hostName": name], in: db)
        }
    }
}

/// The stored fields of tournaments/{id}: challenge IDs instead of the challenges.
private struct TournamentRecord: Decodable {
    let id: String
    let name: String
    let hostId: String
    let hostName: String
    let categoryName: String
    let visibility: ContentVisibility
    let challengeIds: [String]
    let createdAt: Date?

    func tournament(with challenges: [Challenge]) -> Tournament {
        Tournament(id: id, name: name, hostName: hostName, categoryName: categoryName,
                   challenges: challenges, hostId: hostId, visibility: visibility)
    }
}
