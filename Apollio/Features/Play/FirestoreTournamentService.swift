
import Foundation
import FirebaseAuth
import FirebaseFirestore

/// Loads real tournaments and their linked challenges from Firestore.
final class FirestoreTournamentService: TournamentService, @unchecked Sendable {

    private let db = Firestore.firestore()

    var playerID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var tournamentsCollection: CollectionReference {
        db.collection("tournaments")
    }

    private var challengesCollection: CollectionReference {
        db.collection("challenges")
    }

    // MARK: - Public tournaments

    func tournaments() async throws -> [Tournament] {
        let snapshot = try await tournamentsCollection
            .whereField("visibility", isEqualTo: "public")
            .getDocuments()

        var loaded: [Tournament] = []

        for document in snapshot.documents {
            do {
                let tournament = try await loadTournament(document)
                loaded.append(tournament)
            } catch {
                print("Could not load tournament \(document.documentID): \(error)")
            }
        }

        return loaded.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    // MARK: - One tournament

    func tournament(id: String) async throws -> Tournament {
        let document = try await tournamentsCollection
            .document(id)
            .getDocument()

        guard document.exists else {
            throw ServiceError.notFound
        }

        return try await loadTournament(document)
    }

    // MARK: - Decode tournament and linked challenges

    private func loadTournament(
        _ document: DocumentSnapshot
    ) async throws -> Tournament {

        guard let data = document.data() else {
            throw ServiceError.notFound
        }

        let record = try Firestore.Decoder().decode(
            TournamentDocument.self,
            from: data
        )

        guard Tournament.challengeLimits.contains(record.challengeIds.count) else {
            throw ServiceError.notFound
        }

        var linkedChallenges: [Challenge] = []

        // Fetch in the same order saved by the Host.
        for challengeID in record.challengeIds {
            let challengeDocument = try await challengesCollection
                .document(challengeID)
                .getDocument()

            // A deleted/missing linked challenge must not prevent the rest of the tournament
            // from loading. Removed challenges are skipped as well.
            guard challengeDocument.exists,
                  let challenge = try FirestoreCoding.decode(Challenge.self, from: challengeDocument),
                  challenge.status != .removed else {
                continue
            }

            linkedChallenges.append(challenge)
        }

        return Tournament(
            id: document.documentID,
            name: record.name,
            hostName: record.hostName,
            categoryName: record.categoryName,
            challenges: linkedChallenges,
            hostId: record.hostId,
            visibility: record.visibility
        )
    }
}

// MARK: - Firestore document structure

private struct TournamentDocument: Decodable {
    let name: String
    let hostId: String
    let hostName: String
    let categoryName: String
    let visibility: ContentVisibility
    let challengeIds: [String]
    let createdAt: Date?
}
