//
//  Question.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// One quiz question. Stored inside its quiz (quizzes/{id}.questions) without the
/// correct answer: answers are kept in quizzes/{id}/private/answers, which players
/// can't read. QuizService joins them back for the owner, admins and hosts.
struct Question: Identifiable, Hashable, Codable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case multipleChoice
        case trueFalse
    }

    var id = UUID().uuidString
    var type: Kind = .multipleChoice
    var text: String
    /// Two to four answers. True or false questions use ["True", "False"].
    var options: [String]
    /// Index of the correct answer in `options`, or `hiddenAnswer` when the
    /// current user isn't allowed to see it.
    var correctIndex: Int

    static let minimumOptions = 2
    static let maximumOptions = 4
    /// `correctIndex` when the answer wasn't loaded (e.g. someone else's quiz in a list).
    static let hiddenAnswer = -1

    var isAnswerHidden: Bool { correctIndex == Self.hiddenAnswer }

    var correctAnswer: String? {
        options.indices.contains(correctIndex) ? options[correctIndex] : nil
    }

    /// Text filled in, enough answers, none empty, and a valid correct answer.
    var isComplete: Bool {
        !InputValidator.trimmed(text).isEmpty
            && (Self.minimumOptions...Self.maximumOptions).contains(options.count)
            && options.allSatisfy { !InputValidator.trimmed($0).isEmpty }
            && options.indices.contains(correctIndex)
    }
}

extension Question {
    private enum CodingKeys: String, CodingKey {
        case id, type, text, options, correctIndex
    }

    /// Quiz documents don't store `correctIndex`, so it may be missing.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decodeIfPresent(Kind.self, forKey: .type) ?? .multipleChoice
        text = try container.decode(String.self, forKey: .text)
        options = try container.decode([String].self, forKey: .options)
        correctIndex = try container.decodeIfPresent(Int.self, forKey: .correctIndex) ?? Self.hiddenAnswer
    }
}
