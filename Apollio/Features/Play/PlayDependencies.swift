
import Foundation

/// Single place that decides which Play services the app uses.
enum PlayDependencies {
    
    // Existing Play service.
    static let service: any PlayService = PreviewPlayService()
    
    // Real Firebase player service when Firebase is configured.
    static let playerService: any PlayerChallengeService =
    FirebaseSetup.isConfigured
    ? FirestorePlayService()
    : OfflinePlayerChallengeService()
    
    // No tournament samples.
    // A Firestore implementation will be connected after the
    // tournament data structure is approved and implemented.
    static let tournamentService: any TournamentService =
    FirebaseSetup.isConfigured
    ? FirestoreTournamentService()
    : OfflineTournamentService()
    
    /// Placeholder used when Firebase isn't configured.
    final class OfflinePlayerChallengeService:
        PlayerChallengeService,
        @unchecked Sendable {
        
        var playerID: String { "" }
        
        func discoverChallenges() async throws -> [Challenge] {
            []
        }
        
        func categories() async throws -> [String] {
            []
        }
        
        func join(code: String, playerName: String) async throws -> Challenge {
            throw ServiceError.notFound
        }
        
        func challengeUpdates(
            for challengeID: String
        ) -> AsyncThrowingStream<Challenge, Error> {
            AsyncThrowingStream {
                $0.finish(throwing: ServiceError.notFound)
            }
        }
        
        func participantUpdates(
            for challengeID: String
        ) -> AsyncThrowingStream<[Participant], Error> {
            AsyncThrowingStream {
                $0.finish(throwing: ServiceError.notFound)
            }
        }
        
        func setReady(in challengeID: String) async throws {
            throw ServiceError.notFound
        }
        
        func leave(_ challenge: Challenge) async throws {
            throw ServiceError.notFound
        }
        
        func submitAnswer(
            selectedIndex: Int?,
            for challenge: Challenge
        ) async throws {
            throw ServiceError.notFound
        }
        
        func answer(
            for challengeID: String,
            questionIndex: Int
        ) async throws -> ChallengeAnswer? {
            nil
        }
    }
}
