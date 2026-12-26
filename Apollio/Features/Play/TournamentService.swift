import Foundation

/// What the Play tab needs to show tournaments.
/// The views never know where the data comes from. Today `PreviewTournamentService` gives
/// sample data. When the host's tournament feature saves tournaments to Firestore, a
/// Firestore service that conforms to this protocol replaces it (see PlayDependencies).
protocol TournamentService: Sendable {
    /// The current player's UID, to highlight their rows.
    var playerID: String { get }

    /// Public tournaments shown in Discover, each with its challenges (latest state, with results).
    func tournaments() async throws -> [Tournament]

    /// One tournament again, to refresh the standings after a challenge.
    func tournament(id: String) async throws -> Tournament
}

// MARK: - Offline

/// Placeholder: no tournaments. Use it where Firebase isn't available.
struct OfflineTournamentService: TournamentService {
    var playerID: String { "" }

    func tournaments() async throws -> [Tournament] { [] }

    func tournament(id: String) async throws -> Tournament {
        throw ServiceError.notFound
    }
}

// MARK: - Preview (TEMPORARY sample data)

// Delete this when the real service is ready and change PlayDependencies.tournamentService.
// The sample challenges are not real Firestore documents, so "Play" on them only shows the
// screens, it can't run a live game.

struct PreviewTournamentService: TournamentService {
    /// "Omar H." is the current player in the samples.
    var playerID: String { "u2" }

    func tournaments() async throws -> [Tournament] {
        try? await Task.sleep(for: .milliseconds(300))
        return Self.samples
    }

    func tournament(id: String) async throws -> Tournament {
        try? await Task.sleep(for: .milliseconds(200))
        guard let tournament = Self.samples.first(where: { $0.id == id }) else {
            throw ServiceError.notFound
        }
        return tournament
    }

    // MARK: Sample data

    private static func result(_ name: String, score: Int, correct: Int, seconds: Int,
                               rank: Int, xp: Int) -> PlayerResult {
        PlayerResult(name: name, score: score, correctCount: correct,
                     totalSeconds: seconds, rank: rank, xpEarned: xp)
    }

    private static func challenge(_ id: String, _ name: String, status: Challenge.Status,
                                  code: String?, results: [String: PlayerResult]? = nil) -> Challenge {
        var item = Challenge(
            id: id, name: name, hostId: "host-1", hostName: "Alex Kareem",
            quizId: "quiz-\(id)", quizTitle: name, categoryId: "bahrain", categoryName: "Bahrain",
            questionCount: 3, secondsPerQuestion: 20, visibility: .public,
            maxPlayers: 20, playerCount: results?.count ?? 0, status: status, joinCode: code)
        item.results = results
        return item
    }

    /// Internal (not private) so the previews can use it.
    static let samples: [Tournament] = {
        // Bahrain Cup: two rounds finished, the last one is live. Omar leads.
        let heritage = challenge("t1-c1", "Round 1 · Heritage", status: .completed, code: "274819", results: [
            "u1": result("Lina M.", score: 2_700, correct: 3, seconds: 20, rank: 1, xp: 60),
            "u2": result("Omar H.", score: 2_350, correct: 3, seconds: 26, rank: 2, xp: 50),
            "u3": result("Sami A.", score: 1_400, correct: 2, seconds: 31, rank: 3, xp: 40),
            "u4": result("Noor K.", score: 900, correct: 1, seconds: 38, rank: 4, xp: 20)
        ])
        let history = challenge("t1-c2", "Round 2 · History", status: .completed, code: "310452", results: [
            "u1": result("Lina M.", score: 1_800, correct: 2, seconds: 24, rank: 3, xp: 40),
            "u2": result("Omar H.", score: 2_600, correct: 3, seconds: 22, rank: 1, xp: 60),
            "u3": result("Sami A.", score: 2_100, correct: 3, seconds: 29, rank: 2, xp: 50),
            "u4": result("Noor K.", score: 500, correct: 1, seconds: 40, rank: 4, xp: 20)
        ])
        let decider = challenge("t1-c3", "Round 3 · Final", status: .live, code: "558201")

        // Science Series: nothing played yet.
        let science1 = challenge("t2-c1", "Round 1 · Space", status: .waiting, code: "602114")
        let science2 = challenge("t2-c2", "Round 2 · Nature", status: .draft, code: nil)

        // Spring Trivia Cup: finished, so the winner is shown.
        let spring1 = challenge("t3-c1", "Round 1 · Pearls", status: .completed, code: "718230", results: [
            "u1": result("Lina M.", score: 2_900, correct: 3, seconds: 18, rank: 1, xp: 60),
            "u3": result("Sami A.", score: 2_200, correct: 3, seconds: 27, rank: 2, xp: 50),
            "u2": result("Omar H.", score: 1_500, correct: 2, seconds: 30, rank: 3, xp: 30)
        ])
        let spring2 = challenge("t3-c2", "Round 2 · Forts", status: .completed, code: "833905", results: [
            "u3": result("Sami A.", score: 2_800, correct: 3, seconds: 19, rank: 1, xp: 60),
            "u1": result("Lina M.", score: 2_300, correct: 3, seconds: 25, rank: 2, xp: 50),
            "u2": result("Omar H.", score: 1_100, correct: 2, seconds: 33, rank: 3, xp: 30)
        ])

        return [
            Tournament(id: "t1", name: "Bahrain Cup", hostName: "Alex Kareem",
                       categoryName: "Bahrain", challenges: [heritage, history, decider]),
            Tournament(id: "t2", name: "Science Series", hostName: "Alex Kareem",
                       categoryName: "Science", challenges: [science1, science2]),
            Tournament(id: "t3", name: "Spring Trivia Cup", hostName: "Mariam S.",
                       categoryName: "History", challenges: [spring1, spring2])
        ]
    }()
}
