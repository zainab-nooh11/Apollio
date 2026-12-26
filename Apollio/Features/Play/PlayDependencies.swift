import Foundation

/// Single place that decides which PlayService the app uses.
enum PlayDependencies {
    // Existing Play screens
    static let service: any PlayService = PreviewPlayService()

    // Real Firebase service when GoogleService-Info.plist exists,
    // otherwise an offline placeholder so the app doesn't crash.
    static let playerService: any PlayerChallengeService =
        FirebaseSetup.isConfigured
        ? FirestorePlayService()
        : OfflinePlayerChallengeService()

    // Tournaments (2-3 challenges, scores added together).
    // TEMPORARY: sample data until the host's tournament feature saves tournaments to Firestore.
    static let tournamentService: any TournamentService = PreviewTournamentService()
}

/// Placeholder used when Firebase isn't configured.
/// Shows empty lists and fails gracefully instead of crashing.
final class OfflinePlayerChallengeService: PlayerChallengeService, @unchecked Sendable {

    var playerID: String { "" }

    func discoverChallenges() async throws -> [Challenge] { [] }

    func categories() async throws -> [String] { [] }

    func join(code: String, playerName: String) async throws -> Challenge {
        throw ServiceError.notFound
    }

    func challengeUpdates(for challengeID: String) -> AsyncThrowingStream<Challenge, Error> {
        AsyncThrowingStream { $0.finish(throwing: ServiceError.notFound) }
    }

    func participantUpdates(for challengeID: String) -> AsyncThrowingStream<[Participant], Error> {
        AsyncThrowingStream { $0.finish(throwing: ServiceError.notFound) }
    }

    func setReady(in challengeID: String) async throws {
        throw ServiceError.notFound
    }

    func leave(_ challenge: Challenge) async throws {
        throw ServiceError.notFound
    }

    func submitAnswer(selectedIndex: Int?, for challenge: Challenge) async throws {
        throw ServiceError.notFound
    }

    func answer(for challengeID: String, questionIndex: Int) async throws -> ChallengeAnswer? {
        nil
    }
}
