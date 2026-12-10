//
//  AdminContentModels.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation

// MARK: - Users

enum UserStatus: Sendable {
    case active, suspended, reported

    var title: String {
        switch self {
        case .active:    "Active"
        case .suspended: "Suspended"
        case .reported:  "Reported"
        }
    }
}

/// The segments above the users list: All / Active / Suspended / Reported.
enum UserFilter: CaseIterable, Identifiable, Hashable {
    case all, active, suspended, reported

    var id: Self { self }

    var title: String {
        switch self {
        case .all:       "All"
        case .active:    "Active"
        case .suspended: "Suspended"
        case .reported:  "Reported"
        }
    }

    func includes(_ status: UserStatus) -> Bool {
        switch self {
        case .all:       true
        case .active:    status == .active
        case .suspended: status == .suspended
        case .reported:  status == .reported
        }
    }
}

struct ManagedUser: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var username: String
    var email: String
    var status: UserStatus
    var level: Int
    var challengesMade: Int
    var reports: Int
    var joined: Date
}

// MARK: - Quizzes and questions

enum QuizStatus: Sendable {
    case active, reported, removed

    var title: String {
        switch self {
        case .active:   "Active"
        case .reported: "Reported"
        case .removed:  "Removed"
        }
    }
}

/// The segments above the quizzes list: All / Active / Reported / Removed.
enum QuizFilter: CaseIterable, Identifiable, Hashable {
    case all, active, reported, removed

    var id: Self { self }

    var title: String {
        switch self {
        case .all:      "All"
        case .active:   "Active"
        case .reported: "Reported"
        case .removed:  "Removed"
        }
    }

    func includes(_ status: QuizStatus) -> Bool {
        switch self {
        case .all:      true
        case .active:   status == .active
        case .reported: status == .reported
        case .removed:  status == .removed
        }
    }
}

struct ManagedQuestion: Identifiable, Hashable, Sendable {
    let id: String
    var text: String
    var options: [String]
    var correctIndex: Int
}

struct ManagedQuiz: Identifiable, Hashable, Sendable {
    let id: String
    var title: String
    var category: String
    var creatorName: String
    var status: QuizStatus
    var challenges: Int
    var reports: Int
    var questions: [ManagedQuestion]

    /// "1 question", "12 questions"
    var questionCountText: String {
        "\(questions.count) question\(questions.count == 1 ? "" : "s")"
    }
}

// MARK: - Navigation values (what gets pushed on the dashboard's NavigationStack)

struct UserDetailRoute: Hashable { let userID: String }
struct QuizDetailRoute: Hashable { let quizID: String }
struct ReviewQuestionRoute: Hashable { let quizID: String; let questionID: String }
/// `questionID == nil` means "add a new question".
struct QuestionFormRoute: Hashable { let quizID: String; let questionID: String? }

enum AdminContentError: LocalizedError {
    case notFound

    var errorDescription: String? {
        "That item no longer exists."
    }
}
