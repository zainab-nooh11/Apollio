import Foundation

// MARK: - Data models
// These types are the contract between the Play tab and whoever provides the data
// (Create Quiz / backend). The Play screens only display them, they never create them.

// `Challenge` is the shared model in Core/Models/Challenge.swift (one model for host and players).
// It keeps the names these screens use: title, code, category, players, isPublic, displayCode.

/// A player shown in the waiting room.
struct Participant: Identifiable, Sendable {
    let id: String
    var name: String
    var isReady: Bool
    /// True for the current user, so the UI knows which row is "me".
    var isMe: Bool
}

/// Difficulty chosen by the quiz creator. Harder questions earn more points and XP.
enum Difficulty: String, Sendable, Codable, Hashable {
    case easy, medium, hard

    var title: String { rawValue.capitalized }

    var multiplier: Double {
        switch self {
        case .easy:   1.0
        case .medium: 1.5
        case .hard:   2.0
        }
    }
}

/// Scoring stand-in (a real server would do this).
/// Faster answers earn more, harder questions earn more.
enum Scoring {
    static func reward(secondsTaken: Int, limit: Int?, difficulty: Difficulty) -> (points: Int, xp: Int) {
        // With no time limit, 30 seconds is the reference.
        let limit = Double(max(limit ?? 30, 1))
        // 1 = instant answer, 0 = used all the time.
        let speed = min(1, max(0, limit - Double(secondsTaken)) / limit)
        let m = difficulty.multiplier
        return (Int((500 + 500 * speed) * m), Int((20 + 60 * speed) * m))
    }
}

/// One multiple-choice question (created by the quiz creator).
struct QuizQuestion: Identifiable, Sendable {
    let id: String
    var topic: String
    var text: String
    var options: [String]
    var correctIndex: Int
    var difficulty: Difficulty = .medium
}

/// The player's answer to one question, sent to the server when the quiz ends.
struct SubmittedAnswer: Sendable {
    var questionID: String
    /// Index of the chosen option, or nil when the time ran out.
    var selectedIndex: Int?
    var secondsTaken: Int
}

/// Final result calculated by the server (points and XP are NOT calculated in the app).
struct ChallengeResult: Hashable, Sendable {
    var correct: Int
    var total: Int
    var seconds: Int
    var points: Int
    var xp: Int
}

/// One row of the final leaderboard.
struct LeaderboardEntry: Identifiable, Sendable {
    let id: String
    var name: String
    var points: Int
    /// True for the current user, so the row can be highlighted.
    var isMe: Bool
}

/// Reasons why joining a challenge can fail (each has its own message in the Figma design).
enum JoinError: Error, Equatable {
    case required
    case notFound
    /// Removed, or not open to players.
    case expired
    /// Completed: its results stay, but nobody can join.
    case ended
    case full
    case started
    case hostCannotJoin
    case alreadyLeft
    /// A later challenge of a public tournament: it opens after challenge `after` ends.
    case notYetOpen(after: Int)
    /// Network or unknown error.
    case unavailable

    @MainActor var message: String {
        switch self {
        case .required:       L("Challenge code is required")
        case .notFound:       "We couldn't find a challenge with this code"
        case .expired:        "This challenge is no longer available"
        case .ended:          "This challenge has already ended."
        case .full:           "This challenge is full"
        case .started:        "This challenge has already started. Only players who joined earlier can return"
        case .hostCannotJoin: "You cannot join a challenge that you are hosting"
        case .alreadyLeft:    "You left this live challenge and cannot rejoin"
        case .notYetOpen(let number):
            String(format: L("This challenge is part of a tournament. You can join it after challenge %d ends."), number)
        case .unavailable:    "Couldn't reach the server. Try again"
        }
    }
}
