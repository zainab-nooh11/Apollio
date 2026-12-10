//
//  Question.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// One quiz question. Stored inside its quiz (quizzes/{id}.questions),
/// and copied into a challenge when the challenge is created.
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
    /// Index of the correct answer in `options`.
    var correctIndex: Int

    static let minimumOptions = 2
    static let maximumOptions = 4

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
