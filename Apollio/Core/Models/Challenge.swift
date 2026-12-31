//
//  Challenge.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation

/// A multiplayer session that uses a quiz. One shared model for the host (Features 2–4),
/// players (Features 11–12) and admins (Feature 8).
/// Firestore: challenges/{id}. Field meanings: Docs/FIREBASE_SCHEMA.md.
/// The full question list is never stored here: the host keeps it on their device.
struct Challenge: Identifiable, Hashable, Codable, Sendable {
    enum Status: String, Codable, CaseIterable, Sendable {
        case draft, waiting, live, completed
        /// Removed by an administrator (Feature 8). The quiz is kept.
        case removed

        var title: String { rawValue.capitalized }
    }

    /// Maximum Players: host not counted. (Design Document: 2–30; raised to 50 by team decision.)
    static let playerLimits = 2...50
    static let defaultMaxPlayers = 20
    /// The host can delete a challenge until it's completed (results are kept). The rules check this too.
    static let deletableStatuses: [Status] = [.draft, .waiting, .live]
    /// Ready players needed before the host can start (host not counted). Rule enforced.
    static let minimumReadyPlayersToStart = 2
    static let maximumNameLength = 50

    var id: String
    var name: String
    var hostId: String
    var hostName: String
    var quizId: String
    var quizTitle: String
    var categoryId: String
    var categoryName: String
    var questionCount: Int
    /// From the quiz. nil means no time limit: the host moves to the next question.
    var secondsPerQuestion: Int?
    /// Copied from the quiz. nil for challenges created before this field existed: show nothing.
    var difficulty: Quiz.Difficulty?
    var visibility: ContentVisibility = .public
    var maxPlayers = Challenge.defaultMaxPlayers
    var playerCount = 0
    var status: Status = .draft
    /// 6 digits, reserved in joinCodes/. Set when the lobby opens.
    var joinCode: String?
    /// -1 before the first question.
    var currentQuestionIndex = -1
    /// The question being played, without its answer.
    var currentQuestion: LiveQuestion?
    var questionStartedAt: Date?
    var answersOpen = false
    /// Set only after the question closes.
    var revealedAnswerIndex: Int?
    /// Cumulative standings by player UID, updated once after each question is scored
    /// (the leaderboard shown between questions). See ScoreCalculator.
    var standings: [String: PlayerStanding]?
    /// The last question whose points are included in `standings`; -1 before any.
    /// Scoring a question only when this is lower makes scoring safe to retry.
    var lastScoredQuestionIndex = -1
    /// Final leaderboard by player UID, written once by the host at the end.
    var results: [String: PlayerResult]?
    var reportCount = 0
    var createdAt: Date?
    var startedAt: Date?
    var endedAt: Date?

    /// True until the first save (the server sets `createdAt`).
    var isNew: Bool { createdAt == nil }

    /// Final leaderboard rows, best rank first.
    var leaderboard: [PlayerResult] {
        (results ?? [:]).map { uid, result in
            var result = result
            result.playerId = uid
            return result
        }
        .sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }
    }

    /// "12 questions"
    var questionCountText: String {
        L("\(questionCount) question\(questionCount == 1 ? "" : "s")")
    }
}

/// The question currently shown to players (`currentQuestion`). Never contains the answer.
struct LiveQuestion: Hashable, Codable, Sendable {
    var text: String
    var options: [String]
    var type: Question.Kind = .multipleChoice
}

/// One player's final result in the challenge's `results` map.
struct PlayerResult: Identifiable, Hashable, Codable, Sendable {
    var name: String
    var score: Int
    var correctCount: Int
    var totalSeconds: Int
    var rank: Int
    var xpEarned: Int
    /// The map key. Not stored inside the result.
    var playerId = ""

    var id: String { playerId }

    private enum CodingKeys: String, CodingKey {
        case name, score, correctCount, totalSeconds, rank, xpEarned
    }
}

/// challenges/{id}/players/{uid}. Scores aren't stored here (see `Challenge.results`).
struct ChallengePlayer: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var name: String
    var isReady = false
    var hasLeft = false
    var joinedAt: Date?
}

/// challenges/{id}/answers/{questionIndex}_{uid}. One per player per question.
struct ChallengeAnswer: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var playerId: String
    var questionIndex: Int
    /// nil when the time ran out.
    var selectedIndex: Int?
    var answeredAt: Date?

    static func documentID(questionIndex: Int, playerId: String) -> String {
        "\(questionIndex)_\(playerId)"
    }
}

// MARK: - Creating from a quiz

extension Challenge {
    /// A new, unsaved challenge for `quiz`, named after it.
    init(id: String, quiz: Quiz, categoryName: String, host: AppUser) {
        self.init(id: id, name: String(quiz.title.prefix(Self.maximumNameLength)),
                  hostId: host.id, hostName: host.fullName,
                  quizId: quiz.id, quizTitle: quiz.title,
                  categoryId: quiz.categoryId, categoryName: categoryName,
                  questionCount: quiz.questions.count, secondsPerQuestion: quiz.secondsPerQuestion,
                  difficulty: quiz.difficulty)
    }

    /// Switches a draft to another quiz, keeping its name and settings.
    mutating func use(_ quiz: Quiz, categoryName: String) {
        quizId = quiz.id
        quizTitle = quiz.title
        categoryId = quiz.categoryId
        self.categoryName = categoryName
        questionCount = quiz.questions.count
        secondsPerQuestion = quiz.secondsPerQuestion
        difficulty = quiz.difficulty
    }
}

// MARK: - Decoding

extension Challenge {
    private enum CodingKeys: String, CodingKey {
        case id, name, hostId, hostName, quizId, quizTitle, categoryId, categoryName, questionCount,
             secondsPerQuestion, difficulty, visibility, maxPlayers, playerCount, status, joinCode,
             currentQuestionIndex, currentQuestion, questionStartedAt, answersOpen, revealedAnswerIndex,
             standings, lastScoredQuestionIndex, results, reportCount, createdAt, startedAt, endedAt
    }

    /// Fields with a default may be missing, so older or partial documents still decode.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        hostId = try c.decode(String.self, forKey: .hostId)
        hostName = try c.decodeIfPresent(String.self, forKey: .hostName) ?? ""
        quizId = try c.decode(String.self, forKey: .quizId)
        quizTitle = try c.decodeIfPresent(String.self, forKey: .quizTitle) ?? ""
        categoryId = try c.decodeIfPresent(String.self, forKey: .categoryId) ?? ""
        categoryName = try c.decodeIfPresent(String.self, forKey: .categoryName) ?? ""
        questionCount = try c.decodeIfPresent(Int.self, forKey: .questionCount) ?? 0
        secondsPerQuestion = try c.decodeIfPresent(Int.self, forKey: .secondsPerQuestion)
        difficulty = try c.decodeIfPresent(Quiz.Difficulty.self, forKey: .difficulty)
        visibility = try c.decodeIfPresent(ContentVisibility.self, forKey: .visibility) ?? .public
        maxPlayers = try c.decodeIfPresent(Int.self, forKey: .maxPlayers) ?? Self.defaultMaxPlayers
        playerCount = try c.decodeIfPresent(Int.self, forKey: .playerCount) ?? 0
        status = try c.decodeIfPresent(Status.self, forKey: .status) ?? .draft
        joinCode = try c.decodeIfPresent(String.self, forKey: .joinCode)
        currentQuestionIndex = try c.decodeIfPresent(Int.self, forKey: .currentQuestionIndex) ?? -1
        currentQuestion = try c.decodeIfPresent(LiveQuestion.self, forKey: .currentQuestion)
        questionStartedAt = try c.decodeIfPresent(Date.self, forKey: .questionStartedAt)
        answersOpen = try c.decodeIfPresent(Bool.self, forKey: .answersOpen) ?? false
        revealedAnswerIndex = try c.decodeIfPresent(Int.self, forKey: .revealedAnswerIndex)
        standings = try c.decodeIfPresent([String: PlayerStanding].self, forKey: .standings)
        lastScoredQuestionIndex = try c.decodeIfPresent(Int.self, forKey: .lastScoredQuestionIndex) ?? -1
        results = try c.decodeIfPresent([String: PlayerResult].self, forKey: .results)
        reportCount = try c.decodeIfPresent(Int.self, forKey: .reportCount) ?? 0
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        startedAt = try c.decodeIfPresent(Date.self, forKey: .startedAt)
        endedAt = try c.decodeIfPresent(Date.self, forKey: .endedAt)
    }
}

// MARK: - Play tab compatibility (Layal, Features 11–12)
// Names her screens already use, so they keep working with the shared model.

extension Challenge {
    var title: String { name }
    /// Join code, or "" before the lobby opens.
    var code: String { joinCode ?? "" }
    var category: String { categoryName }
    var players: Int { playerCount }
    var isPublic: Bool { visibility == .public }

    /// "274819" → "274 819"
    var displayCode: String {
        guard code.count == 6 else { return code }
        return "\(code.prefix(3)) \(code.suffix(3))"
    }

    /// Matches the Play tab's preview samples.
    init(id: String, title: String, code: String, category: String, questionCount: Int,
         players: Int, maxPlayers: Int, secondsPerQuestion: Int?, isPublic: Bool) {
        self.init(id: id, name: title, hostId: "", hostName: "", quizId: "", quizTitle: title,
                  categoryId: "", categoryName: category, questionCount: questionCount,
                  secondsPerQuestion: secondsPerQuestion, visibility: isPublic ? .public : .private,
                  maxPlayers: maxPlayers, playerCount: players, status: .waiting, joinCode: code)
    }
}
