import Foundation

// TEMPORARY: sample data so the screens can run before the backend exists.
// Delete this file when the real service is ready and change PlayDependencies.service.
struct PreviewPlayService: PlayService {
    private static let challenges: [Challenge] = [
        Challenge(id: "c1", title: "Bahrain Heritage", code: "274819", category: "Bahrain",
                  questionCount: 12, players: 18, maxPlayers: 30, secondsPerQuestion: 20, isPublic: true),
        Challenge(id: "c2", title: "Science Sprint", code: "310452", category: "Science",
                  questionCount: 10, players: 9, maxPlayers: 20, secondsPerQuestion: 20, isPublic: true),
        Challenge(id: "c3", title: "Rooted in Nature", code: "558201", category: "Nature",
                  questionCount: 20, players: 3, maxPlayers: 20, secondsPerQuestion: 20, isPublic: true),
        Challenge(id: "c4", title: "Bahrain Through Time", code: "902337", category: "History",
                  questionCount: 10, players: 24, maxPlayers: 30, secondsPerQuestion: 20, isPublic: true)
    ]

    /// Test codes: 274819 works, 274820 expired, 274821 full, 274822 started, empty = required.
    func join(code: String) async throws -> Challenge {
        let digits = code.filter(\.isNumber)
        guard !digits.isEmpty else { throw JoinError.required }
        try? await Task.sleep(for: .milliseconds(600))
        switch digits {
        case "274820": throw JoinError.expired
        case "274821": throw JoinError.full
        case "274822": throw JoinError.started
        default:       return Self.challenges[0]
        }
    }

    func challenges() async throws -> [Challenge] { Self.challenges }

    func categories() async throws -> [String] { ["Bahrain", "Science", "History", "Nature"] }
}
