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

// MARK: - Challenges

enum ChallengeVisibility: Sendable {
    case publicChallenge, privateChallenge

    var title: String {
        switch self {
        case .publicChallenge:  "Public"
        case .privateChallenge: "Private"
        }
    }
}

enum ChallengeState: Sendable {
    case waiting, live, reported

    var title: String {
        switch self {
        case .waiting:  "Waiting"
        case .live:     "Live"
        case .reported: "Reported"
        }
    }
}

/// The segments above the challenges list: All / Live / Reported.
enum ChallengeFilter: CaseIterable, Identifiable, Hashable {
    case all, live, reported

    var id: Self { self }

    var title: String {
        switch self {
        case .all:      "All"
        case .live:     "Live"
        case .reported: "Reported"
        }
    }

    func includes(_ state: ChallengeState) -> Bool {
        switch self {
        case .all:      true
        case .live:     state == .live
        case .reported: state == .reported
        }
    }
}

struct ManagedChallenge: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var hostName: String
    var quizID: String
    var quizTitle: String
    var visibility: ChallengeVisibility
    var state: ChallengeState
    var joinCode: String
    var players: Int

    /// The word on the right of each row: Reported and Live win, otherwise Public / Private.
    var listTag: String {
        switch state {
        case .reported: "Reported"
        case .live:     "Live"
        case .waiting:  visibility.title
        }
    }
}

// MARK: - Categories

struct ManagedCategory: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var descriptionText: String
    var isVisibleToCreators: Bool
    var quizCount: Int
    var liveChallengeCount: Int

    /// "24 quizzes · 6 live challenges"
    var usageText: String {
        let quizzes = "\(quizCount) quiz\(quizCount == 1 ? "" : "zes")"
        let challenges = "\(liveChallengeCount) live challenge\(liveChallengeCount == 1 ? "" : "s")"
        return "\(quizzes) · \(challenges)"
    }
}

// MARK: - Navigation values (what gets pushed on the dashboard's NavigationStack)

struct UserDetailRoute: Hashable { let userID: String }
struct QuizDetailRoute: Hashable { let quizID: String }
struct ReviewQuestionRoute: Hashable { let quizID: String; let questionID: String }
/// `questionID == nil` means "add a new question".
struct QuestionFormRoute: Hashable { let quizID: String; let questionID: String? }
struct ChallengeDetailRoute: Hashable { let challengeID: String }
/// `categoryID == nil` means "add a new category".
struct CategoryFormRoute: Hashable { let categoryID: String? }

enum AdminContentError: LocalizedError {
    case notFound
    case duplicateName

    var errorDescription: String? {
        switch self {
        case .notFound:      "That item no longer exists."
        case .duplicateName: "A category with this name already exists."
        }
    }
}
