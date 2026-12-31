//
//  LiveGame.swift
//  Apollio
//
//  Created by Zainab Nooh on 14/12/2026.
//

import Foundation

// Shared live-game state (Features 4 and 12). The host's device runs the game and is the only
// writer of the challenge document while it's live; every device (host and players) follows
// that document, so all screens show the same question and phase. Flow and rules:
// Docs/FIREBASE_SCHEMA.md, "Live game flow".

/// One player's running total in `Challenge.standings`, written by the host after each question.
struct PlayerStanding: Identifiable, Hashable, Codable, Sendable {
    /// How the player did on the last scored question.
    enum Outcome: String, Codable, Sendable {
        case correct, wrong, noAnswer
    }

    var name: String
    var score: Int
    var correctCount: Int
    var answeredCount: Int
    /// Seconds taken over all scored questions (server times). A missed timed question counts
    /// its full time. Breaks ties between equal scores.
    var totalSeconds: Double
    /// 1 = first. Players with the same score, correct answers and time share a rank (1, 2, 2, 4).
    var rank: Int
    /// Points from the last scored question, for "+850" next to the name.
    var lastPoints: Int
    var lastOutcome: Outcome
    /// The player left the challenge. Their points stay in the standings.
    var hasLeft: Bool
    /// The map key. Not stored inside the standing.
    var playerId = ""

    var id: String { playerId }

    private enum CodingKeys: String, CodingKey {
        case name, score, correctCount, answeredCount, totalSeconds, rank, lastPoints, lastOutcome, hasLeft
    }

    /// A player who hasn't scored yet.
    static func starting(name: String, hasLeft: Bool = false) -> PlayerStanding {
        PlayerStanding(name: name, score: 0, correctCount: 0, answeredCount: 0, totalSeconds: 0,
                       rank: 1, lastPoints: 0, lastOutcome: .noAnswer, hasLeft: hasLeft)
    }
}

extension PlayerStanding {
    /// Decodes older or partial maps (missing counters default to 0).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        score = try c.decodeIfPresent(Int.self, forKey: .score) ?? 0
        correctCount = try c.decodeIfPresent(Int.self, forKey: .correctCount) ?? 0
        answeredCount = try c.decodeIfPresent(Int.self, forKey: .answeredCount) ?? 0
        totalSeconds = try c.decodeIfPresent(Double.self, forKey: .totalSeconds) ?? 0
        rank = try c.decodeIfPresent(Int.self, forKey: .rank) ?? 0
        lastPoints = try c.decodeIfPresent(Int.self, forKey: .lastPoints) ?? 0
        lastOutcome = try c.decodeIfPresent(Outcome.self, forKey: .lastOutcome) ?? .noAnswer
        hasLeft = try c.decodeIfPresent(Bool.self, forKey: .hasLeft) ?? false
    }
}

// MARK: - Phase

extension Challenge {
    /// Where a live challenge is. Derived from the stored fields, so every device agrees.
    enum LivePhase: Int, Comparable, Sendable {
        /// Waiting room, or live before the host opens the first question.
        case notStarted
        /// The current question is open for answers.
        case answering
        /// Answers are closed; the host is scoring the question.
        case closed
        /// The correct answer and the updated standings are showing. The host moves on.
        case revealed
        /// Completed or removed.
        case finished

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var livePhase: LivePhase {
        switch status {
        case .draft, .waiting: return .notStarted
        case .completed, .removed: return .finished
        case .live:
            if currentQuestionIndex < 0 { return .notStarted }
            if answersOpen { return .answering }
            if lastScoredQuestionIndex >= currentQuestionIndex, revealedAnswerIndex != nil { return .revealed }
            return .closed
        }
    }

    /// The current question is the last one.
    var isOnLastQuestion: Bool { currentQuestionIndex >= questionCount - 1 }

    /// "Question 3 of 10"
    var questionProgressText: String {
        L("Question \(max(currentQuestionIndex, 0) + 1) of \(questionCount)")
    }

    /// Standings in display order: best rank first, then by name.
    var rankedStandings: [PlayerStanding] {
        (standings ?? [:]).map { uid, standing in
            var standing = standing
            standing.playerId = uid
            return standing
        }
        .sorted { ($0.rank, $0.name) < ($1.rank, $1.name) }
    }

    /// True if this snapshot is at least as far into the game as `other`. Lets a screen ignore
    /// an older snapshot that arrives after the host's own newer write.
    func isAtOrAfter(_ other: Challenge) -> Bool {
        func order(_ status: Status) -> Int {
            switch status {
            case .draft: 0
            case .waiting: 1
            case .live: 2
            case .completed, .removed: 3
            }
        }
        if order(status) != order(other.status) { return order(status) > order(other.status) }
        if currentQuestionIndex != other.currentQuestionIndex { return currentQuestionIndex > other.currentQuestionIndex }
        return livePhase >= other.livePhase
    }
}

// MARK: - Questions in play

/// The quiz's questions in the order and option order used for one challenge. The host
/// builds it from the quiz (with answers) on their device; it's never stored in Firestore.
/// Shuffling is seeded by the challenge ID, so the host gets the same order if the app
/// restarts or they reopen the challenge.
struct LiveQuestionDeck: Sendable {
    let questions: [Question]

    init(quiz: Quiz, challengeId: String) {
        var generator = SeededGenerator(seed: challengeId)
        var questions = quiz.questions
        if quiz.shuffleQuestions { questions.shuffle(using: &generator) }
        if quiz.shuffleAnswers {
            questions = questions.map { question in
                // True or false keeps its natural order.
                guard question.type == .multipleChoice, question.options.indices.contains(question.correctIndex) else {
                    return question
                }
                var shuffled = question
                let order = Array(question.options.indices).shuffled(using: &generator)
                shuffled.options = order.map { question.options[$0] }
                shuffled.correctIndex = order.firstIndex(of: question.correctIndex) ?? question.correctIndex
                return shuffled
            }
        }
        self.questions = questions
    }

    var count: Int { questions.count }

    /// Every question has its correct answer loaded (the host may see it) and is complete.
    var isPlayable: Bool { !questions.isEmpty && questions.allSatisfy(\.isComplete) }

    /// What players receive for question `index`: no correct answer.
    func liveQuestion(at index: Int) -> LiveQuestion? {
        guard questions.indices.contains(index) else { return nil }
        let question = questions[index]
        return LiveQuestion(text: question.text, options: question.options, type: question.type)
    }

    func correctIndex(at index: Int) -> Int? {
        questions.indices.contains(index) ? questions[index].correctIndex : nil
    }
}

/// A small repeatable random generator (SplitMix64) seeded from a string (FNV-1a),
/// because Swift's String.hashValue changes every launch.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0000_0100_0000_01b3
        }
        state = hash
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }
}
