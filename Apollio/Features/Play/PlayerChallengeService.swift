
import Foundation

/// Firebase operations required by the player side of Live Challenge.
/// The host remains responsible for advancing questions and calculating scores.
protocol PlayerChallengeService: Sendable {

    /// Signed-in player's Firebase UID.
    var playerID: String { get }

    /// Loads public challenges available in Discover.
    func discoverChallenges() async throws -> [Challenge]

    /// Loads visible category names.
    func categories() async throws -> [String]

    /// Joins a waiting challenge using its six-character code.
    func join(code: String, playerName: String) async throws -> Challenge

    /// Listens to the shared challenge document.
    func challengeUpdates(
        for challengeID: String
    ) -> AsyncThrowingStream<Challenge, Error>

    /// Listens to players in the waiting room.
    func participantUpdates(
        for challengeID: String
    ) -> AsyncThrowingStream<[Participant], Error>

    /// Marks the current player as ready.
    func setReady(in challengeID: String) async throws

    /// Marks the player as having left a live challenge.
    func leave(_ challenge: Challenge) async throws

    /// Sends one answer for the current question.
    /// A nil selection means the player's time ran out.
    func submitAnswer(
        selectedIndex: Int?,
        for challenge: Challenge
    ) async throws

    /// Loads the current player's saved answer, if one exists.
    func answer(
        for challengeID: String,
        questionIndex: Int
    ) async throws -> ChallengeAnswer?
}
