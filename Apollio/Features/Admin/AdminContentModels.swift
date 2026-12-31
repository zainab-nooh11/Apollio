//
//  AdminContentModels.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation

// MARK: - Users

/// What is saved in Firestore for a player (same three values as `AppUser.Status`).
nonisolated enum UserStatus: Hashable, Sendable {
    case active, suspended, removed
}

/// What the admin sees next to a player. "Reported" is not saved: it means `reportCount > 0`.
nonisolated enum UserDisplayStatus: Hashable, Sendable {
    case active, suspended, removed, reported

    var title: String {
        switch self {
        case .active:    "Active"
        case .suspended: "Suspended"
        case .removed:   "Removed"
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

    func includes(_ user: ManagedUser) -> Bool {
        switch self {
        case .all:       true
        case .active:    user.status == .active
        case .suspended: user.status == .suspended
        case .reported:  user.reports > 0 && user.status != .removed
        }
    }
}

struct ManagedUser: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var username: String
    var email: String
    /// The saved status (active, suspended or removed).
    var status: UserStatus
    var level: Int
    var challengesMade: Int
    var reports: Int
    var joined: Date

    /// The word shown in the lists: removed and suspended win, then Reported, otherwise Active.
    var displayStatus: UserDisplayStatus {
        switch status {
        case .removed:   .removed
        case .suspended: .suspended
        case .active:    reports > 0 ? .reported : .active
        }
    }
}

// MARK: - Quizzes and questions

/// What is saved in Firestore for a quiz (same three values as `Quiz.Status`).
nonisolated enum QuizStatus: Hashable, Sendable {
    case draft, published, removed
}

/// What the admin sees next to a quiz. "Reported" is not saved: it means `reportCount > 0`.
nonisolated enum QuizDisplayStatus: Hashable, Sendable {
    case draft, active, reported, removed

    var title: String {
        switch self {
        case .draft:    "Draft"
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

    func includes(_ quiz: ManagedQuiz) -> Bool {
        switch self {
        case .all:      true
        case .active:   quiz.status == .published && quiz.reports == 0
        case .reported: quiz.reports > 0 && quiz.status != .removed
        case .removed:  quiz.status == .removed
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

    /// The word shown in the lists: Removed and Draft win, then Reported, otherwise Active.
    var displayStatus: QuizDisplayStatus {
        switch status {
        case .removed:   .removed
        case .draft:     .draft
        case .published: reports > 0 ? .reported : .active
        }
    }

    /// "1 question", "12 questions"
    var questionCountText: String {
        L("\(questions.count) question\(questions.count == 1 ? "" : "s")")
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

// MARK: - Reports

/// What was reported.
nonisolated enum ReportTargetKind: Hashable, Sendable {
    case question, quiz, challenge, user

    var title: String {
        switch self {
        case .question:  "Question"
        case .quiz:      "Quiz"
        case .challenge: "Challenge"
        case .user:      "Player"
        }
    }
}

/// Who made the report: players, or the word filter (it reports offensive words like a player).
nonisolated enum ReportSource: Hashable, Sendable {
    case players, wordFilter
}

/// The two tabs above the reports list: Open / Resolved.
enum ReportTab: CaseIterable, Identifiable, Hashable {
    case open, resolved

    var id: Self { self }
}

struct ManagedReport: Identifiable, Hashable, Sendable {
    let id: String
    var targetKind: ReportTargetKind
    /// The id of the question, quiz, challenge or player that was reported.
    var targetID: String
    /// For a reported question: the quiz it belongs to.
    var quizID: String?
    var title: String
    /// Short and lowercase, for the list: "wrong answer".
    var reason: String
    /// A full sentence, for the details screen: "Answer may be wrong".
    var note: String
    var source: ReportSource
    var playerCount: Int
    var isResolved: Bool
    var notifyCreator: Bool

    /// "Question · 2 players: wrong answer"  or  "Question · caught by the word filter: offensive word"
    var listSubtitle: String {
        switch source {
        case .wordFilter:
            return L("\(targetKind.title) · caught by the word filter: \(reason)")
        case .players:
            let who = playerCount > 1 ? "\(playerCount) players: " : ""
            return L("\(targetKind.title) · \(who)\(reason)")
        }
    }

    /// "Reported by 2 players"
    var reportedByText: String {
        switch source {
        case .wordFilter: L("Reported by the word filter")
        case .players: L("Reported by \(playerCount) player\(playerCount == 1 ? "" : "s")")
        }
    }

    /// The word on the right of each row.
    var tagTitle: String {
        if isResolved { return "Resolved" }
        return source == .wordFilter ? "Filter" : "Open"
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
struct ReviewReportRoute: Hashable { let reportID: String }

enum AdminContentError: LocalizedError {
    case notFound
    case duplicateName

    var errorDescription: String? {
        switch self {
        case .notFound:      L("That item no longer exists.")
        case .duplicateName: "A category with this name already exists."
        }
    }
}
