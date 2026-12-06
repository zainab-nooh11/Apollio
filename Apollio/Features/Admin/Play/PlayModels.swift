import Foundation

// MARK: - Data models
// These types are the contract between the Play tab and whoever provides the data
// (Create Quiz / backend). The Play screens only display them, they never create them.

/// A challenge (live room) that a player can join.
struct Challenge: Identifiable, Hashable, Sendable {
    let id: String
    var title: String
    /// Join code, for example "274819".
    var code: String
    var category: String
    var questionCount: Int
    var players: Int
    var maxPlayers: Int
    /// Time allowed for each question, set by the quiz creator.
    var secondsPerQuestion: Int
    var isPublic: Bool
}

/// Reasons why joining a challenge can fail (each has its own message in the Figma design).
enum JoinError: Error, Equatable {
    case required
    case expired
    case full
    case started
    /// Network or unknown error.
    case unavailable

    var message: String {
        switch self {
        case .required:    "Challenge code is required"
        case .expired:     "This code has expired"
        case .full:        "This challenge is full"
        case .started:     "This challenge has already started"
        case .unavailable: "Couldn't reach the server. Try again"
        }
    }
}
