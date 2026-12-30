
import Foundation
import FirebaseAuth
import FirebaseFirestore

/// Firebase service for the Player side of Live Challenge.
/// The Host remains responsible for questions, scoring and game progression.
final class FirestorePlayService: PlayerChallengeService, @unchecked Sendable {

    private let db = Firestore.firestore()
    private let tournaments = FirestoreTournamentService()

    private var challenges: CollectionReference {
        db.collection("challenges")
    }

    var playerID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    // MARK: - Discover Challenges

    func discoverChallenges() async throws -> [Challenge] {
        try await ServiceError.wrap {
            // Both filters are required: the rules reject the list without the status one.
            let snapshot = try await challenges
                .whereField("visibility", isEqualTo: "public")
                .whereField("status", in: [Challenge.Status.waiting.rawValue, Challenge.Status.live.rawValue])
                .getDocuments()

            return FirestoreCoding.decodeAll(Challenge.self, from: snapshot)
                .filter { $0.status == .waiting || $0.status == .live }
                .sorted {
                    ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast)
                }
        }
    }

    // MARK: - Categories

    func categories() async throws -> [String] {
        try await ServiceError.wrap {
            let snapshot = try await db.collection("categories")
                .whereField("isVisible", isEqualTo: true)
                .getDocuments()

            return FirestoreCoding.decodeAll(QuizCategory.self, from: snapshot)
                .map(\.name)
                .sorted {
                    $0.localizedStandardCompare($1) == .orderedAscending
                }
        }
    }

    // MARK: - Join Challenge

    func join(code: String, playerName: String) async throws -> Challenge {
        let uid = playerID
        let name = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCode = String(code.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
        let validCode = cleanCode.count == 6 && cleanCode.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }

        guard !uid.isEmpty, !name.isEmpty else {
            throw JoinError.unavailable
        }
        guard validCode else {
            throw JoinError.required
        }

        do {
            let codeSnapshot = try await db.collection("joinCodes").document(cleanCode).getDocument()
            guard let challengeID = codeSnapshot.get("challengeId") as? String else {
                throw JoinError.notFound
            }

            let challengeReference = challenges.document(challengeID)
            let playerReference = challengeReference.collection("players").document(uid)

            guard let challenge = try FirestoreCoding.decode(
                Challenge.self,
                from: try await challengeReference.getDocument()
            ) else {
                throw JoinError.notFound
            }

            // The host is never a participant in their own challenge.
            guard challenge.hostId != uid else {
                throw JoinError.hostCannotJoin
            }

            let playerSnapshot = try await playerReference.getDocument()

            // A player who is still in the challenge may return to either the waiting room or
            // the live game. Do not create a second player record or increment playerCount.
            if playerSnapshot.exists {
                let hasLeft = playerSnapshot.get("hasLeft") as? Bool ?? false
                if !hasLeft {
                    switch challenge.status {
                    case .waiting, .live:
                        return challenge
                    case .completed:
                        throw JoinError.ended
                    case .removed, .draft:
                        throw JoinError.expired
                    }
                }

                // A player marked as having left a live challenge cannot rejoin it.
                if challenge.status == .live {
                    throw JoinError.alreadyLeft
                }
            }

            switch challenge.status {
            case .live:
                // New players and players who have left cannot join after the host starts.
                throw JoinError.started
            case .completed:
                throw JoinError.ended
            case .removed, .draft:
                throw JoinError.expired
            case .waiting:
                break
            }

            // Tournament challenges are played in order. Players who already joined returned above.
            if let number = try await tournaments.challengeToFinish(before: challenge) {
                throw JoinError.notYetOpen(after: number)
            }

            guard challenge.playerCount < challenge.maxPlayers else {
                throw JoinError.full
            }

            // If a stale left-player document exists while the challenge is still waiting,
            // reset it. Otherwise create the player's first record.
            let batch = db.batch()
            batch.setData([
                "name": name,
                "isReady": false,
                "hasLeft": false,
                "joinedAt": FieldValue.serverTimestamp()
            ], forDocument: playerReference)
            batch.updateData([
                "playerCount": FieldValue.increment(Int64(1))
            ], forDocument: challengeReference)
            try await batch.commit()

            var joinedChallenge = challenge
            joinedChallenge.playerCount += 1
            return joinedChallenge

        } catch let error as JoinError {
            throw error
        } catch {
            throw ServiceError(error)
        }
    }

    // MARK: - Challenge Updates

    func challengeUpdates(
        for challengeID: String
    ) -> AsyncThrowingStream<Challenge, Error> {

        AsyncThrowingStream { continuation in
            let registration = challenges.document(challengeID)
                .addSnapshotListener { snapshot, error in

                    if let error {
                        continuation.finish(throwing: ServiceError(error))
                        return
                    }

                    guard let snapshot else { return }

                    do {
                        guard let challenge = try FirestoreCoding.decode(
                            Challenge.self,
                            from: snapshot
                        ) else {
                            throw ServiceError.notFound
                        }

                        continuation.yield(challenge)
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }

            let listener = PlayerFirestoreListener(registration)

            continuation.onTermination = { _ in
                listener.remove()
            }
        }
    }

    // MARK: - Participant Updates

    func participantUpdates(
        for challengeID: String
    ) -> AsyncThrowingStream<[Participant], Error> {

        AsyncThrowingStream { continuation in
            let registration = challenges.document(challengeID)
                .collection("players")
                .addSnapshotListener { snapshot, error in

                    if let error {
                        continuation.finish(throwing: ServiceError(error))
                        return
                    }

                    guard let snapshot else { return }

                    let participants = FirestoreCoding
                        .decodeAll(ChallengePlayer.self, from: snapshot)
                        .filter { !$0.hasLeft }
                        .sorted {
                            ($0.joinedAt ?? .distantFuture)
                                < ($1.joinedAt ?? .distantFuture)
                        }
                        .map { player in
                            Participant(
                                id: player.id,
                                name: player.name,
                                isReady: player.isReady,
                                isMe: player.id == self.playerID
                            )
                        }

                    continuation.yield(participants)
                }

            let listener = PlayerFirestoreListener(registration)

            continuation.onTermination = { _ in
                listener.remove()
            }
        }
    }

    // MARK: - Ready

    func setReady(in challengeID: String) async throws {
        guard !playerID.isEmpty else {
            throw ServiceError.permissionDenied
        }

        try await ServiceError.wrap {
            try await challenges.document(challengeID)
                .collection("players")
                .document(playerID)
                .updateData([
                    "isReady": true
                ])
        }
    }

    // MARK: - Leave Challenge

    func leave(_ challenge: Challenge) async throws {
        let uid = playerID
        guard !uid.isEmpty else {
            throw ServiceError.permissionDenied
        }

        let challengeReference = challenges.document(challenge.id)
        let playerReference = challengeReference.collection("players").document(uid)

        // Waiting room: delete the player document and lower playerCount in one batch.
        if challenge.status == .waiting {
            let batch = db.batch()
            batch.deleteDocument(playerReference)
            batch.updateData(
                ["playerCount": FieldValue.increment(Int64(-1))],
                forDocument: challengeReference
            )

            do {
                try await batch.commit()
                return
            } catch {
                // The challenge may have started a moment ago: leave as a live player instead.
            }
        }

        // Live challenge: keep the row in the results, marked as left.
        try await ServiceError.wrap {
            try await playerReference.updateData(["hasLeft": true])
        }
    }

    // MARK: - Submit Answer

    func submitAnswer(
        selectedIndex: Int?,
        for challenge: Challenge
    ) async throws {

        let uid = playerID

        guard !uid.isEmpty,
              challenge.status == .live,
              challenge.answersOpen,
              challenge.currentQuestionIndex >= 0 else {
            throw ServiceError.permissionDenied
        }

        let answerID = ChallengeAnswer.documentID(
            questionIndex: challenge.currentQuestionIndex,
            playerId: uid
        )

        let answerReference = challenges.document(challenge.id)
            .collection("answers")
            .document(answerID)

        var answerData: [String: Any] = [
            "playerId": uid,
            "questionIndex": challenge.currentQuestionIndex,
            "answeredAt": FieldValue.serverTimestamp()
        ]

        answerData["selectedIndex"] = selectedIndex ?? NSNull()

        try await ServiceError.wrap {
            try await answerReference.setData(answerData)
        }
    }

    // MARK: - Load Saved Answer

    func answer(
        for challengeID: String,
        questionIndex: Int
    ) async throws -> ChallengeAnswer? {

        guard !playerID.isEmpty else {
            throw ServiceError.permissionDenied
        }

        let answerID = ChallengeAnswer.documentID(
            questionIndex: questionIndex,
            playerId: playerID
        )

        return try await ServiceError.wrap {
            let snapshot = try await challenges.document(challengeID)
                .collection("answers")
                .document(answerID)
                .getDocument()

            return try FirestoreCoding.decode(
                ChallengeAnswer.self,
                from: snapshot
            )
        }
    }
}

// MARK: - Listener Cleanup

private nonisolated final class PlayerFirestoreListener: @unchecked Sendable {
    private let registration: any ListenerRegistration

    init(_ registration: any ListenerRegistration) {
        self.registration = registration
    }

    func remove() {
        registration.remove()
    }
}
