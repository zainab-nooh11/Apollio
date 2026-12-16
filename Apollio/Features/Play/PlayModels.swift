import Foundation

// MARK: - Data models
// These types are the contract between the Play tab and whoever provides the data
// (Create Quiz / backend). The Play screens only display them, they never create them.

/// A player shown in the waiting room.
struct Participant: Identifiable, Sendable {
    let id: String
    var name: String
    var isReady: Bool
    /// True for the current user, so the UI knows which row is "me".
    var isMe: Bool
}

/// How hard a question is. Harder questions give more points and XP.
enum Difficulty: String, Sendable {
    case easy, medium, hard

    var title: String {
        switch self {
        case .easy:   "Easy"
        case .medium: "Medium"
        case .hard:   "Hard"
        }
    }

    /// Multiplies the points and XP of a correct answer.
    var multiplier: Double {
        switch self {
        case .easy:   1.0
        case .medium: 1.5
        case .hard:   2.0
        }
    }
}

/// One multiple-choice question (created by the quiz creator).
struct QuizQuestion: Identifiable, Sendable {
    let id: String
    var topic: String
    var text: String
    var options: [String]
    var correctIndex: Int
    /// Defaults to medium, so questions from Create Quiz keep working without it.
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
    case expired
    case full
    case started
    /// No quiz has this code.
    case notFound
    /// Network or unknown error.
    case unavailable

    var message: String {
        switch self {
        case .required:    "Challenge code is required"
        case .expired:     "This code has expired"
        case .full:        "This challenge is full"
        case .started:     "This challenge has already started"
        case .notFound:    "We couldn't find a challenge with this code"
        case .unavailable: "Couldn't reach the server. Try again"
        }
    }
}
