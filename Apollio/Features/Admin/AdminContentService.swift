//
//  AdminContentService.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation

protocol AdminContentService: Sendable {
    // Users
    func fetchUsers() async throws -> [ManagedUser]
    func fetchUser(id: String) async throws -> ManagedUser
    func sendWarning(userID: String, message: String) async throws
    func setUserSuspended(userID: String, suspended: Bool) async throws
    func removeUser(userID: String) async throws

    // Quizzes (questions live inside their quiz, so adding / editing / deleting a question = updateQuiz)
    func fetchQuizzes() async throws -> [ManagedQuiz]
    func fetchQuiz(id: String) async throws -> ManagedQuiz
    func updateQuiz(_ quiz: ManagedQuiz) async throws
    /// Marks the quiz as removed (it still shows under the "Removed" filter).
    func deleteQuiz(id: String) async throws
}

// MARK: - Demo implementation

/// Remembers every change while the app is running: suspend a user, edit a quiz, add a question...
/// and the other screens show it.
actor MockAdminContentService: AdminContentService {
    private var users = MockContentData.users
    private var quizzes = MockContentData.quizzes
    private var sentWarnings: [String: [String]] = [:]

    // MARK: Users

    func fetchUsers() async throws -> [ManagedUser] {
        try await pause()
        return users
    }

    func fetchUser(id: String) async throws -> ManagedUser {
        try await pause()
        guard let user = users.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return user
    }

    func sendWarning(userID: String, message: String) async throws {
        try await pause()
        guard users.contains(where: { $0.id == userID }) else { throw AdminContentError.notFound }
        sentWarnings[userID, default: []].append(message)
    }

    func setUserSuspended(userID: String, suspended: Bool) async throws {
        try await pause()
        guard let index = users.firstIndex(where: { $0.id == userID }) else { throw AdminContentError.notFound }
        users[index].status = suspended ? .suspended : .active
    }

    func removeUser(userID: String) async throws {
        try await pause()
        guard users.contains(where: { $0.id == userID }) else { throw AdminContentError.notFound }
        users.removeAll { $0.id == userID }
    }

    // MARK: Quizzes

    func fetchQuizzes() async throws -> [ManagedQuiz] {
        try await pause()
        return quizzes
    }

    func fetchQuiz(id: String) async throws -> ManagedQuiz {
        try await pause()
        guard let quiz = quizzes.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return quiz
    }

    func updateQuiz(_ quiz: ManagedQuiz) async throws {
        try await pause()
        guard let index = quizzes.firstIndex(where: { $0.id == quiz.id }) else { throw AdminContentError.notFound }
        quizzes[index] = quiz
    }

    func deleteQuiz(id: String) async throws {
        try await pause()
        guard let index = quizzes.firstIndex(where: { $0.id == id }) else { throw AdminContentError.notFound }
        quizzes[index].status = .removed
    }

    private func pause() async throws {
        try await Task.sleep(for: .milliseconds(300))
    }
}

// MARK: - Demo data (names and quizzes come from the Figma screens)

private nonisolated enum MockContentData {
    private static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
    }

    static let users: [ManagedUser] = [
        ManagedUser(id: "u1", name: "Sarah A.", username: "sarah_q", email: "sarah@example.com",
                    status: .active, level: 12, challengesMade: 9, reports: 0, joined: date(2023, 11, 3)),
        ManagedUser(id: "u2", name: "Yousif K.", username: "yk_trivia", email: "yousif@example.com",
                    status: .suspended, level: 5, challengesMade: 2, reports: 3, joined: date(2024, 5, 21)),
        ManagedUser(id: "u3", name: "Noor H.", username: "noorh", email: "noor@example.com",
                    status: .active, level: 7, challengesMade: 4, reports: 0, joined: date(2024, 2, 12)),
        ManagedUser(id: "u4", name: "Ali M.", username: "ali_m", email: "ali@example.com",
                    status: .reported, level: 3, challengesMade: 1, reports: 2, joined: date(2024, 8, 9))
    ]

    static let quizzes: [ManagedQuiz] = [
        ManagedQuiz(
            id: "q1", title: "Bahrain Landmarks", category: "Bahrain Culture", creatorName: "Noor H.",
            status: .active, challenges: 3, reports: 0,
            questions: [
                ManagedQuestion(id: "q1-1", text: "Which Bahrain fort is a UNESCO site?",
                             options: ["Riffa Fort", "Qal'at al-Bahrain", "Arad Fort", "Bu Maher Fort"], correctIndex: 1),
                ManagedQuestion(id: "q1-2", text: "Where is the Tree of Life?",
                             options: ["Sakhir Desert", "Muharraq", "Isa Town", "Sitra"], correctIndex: 0),
                ManagedQuestion(id: "q1-3", text: "What is Bahrain's Capital?",
                             options: ["Riffa", "Manama", "Muharraq", "Hamad Town"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q2", title: "Intro to OOP", category: "University", creatorName: "Sarah A.",
            status: .active, challenges: 5, reports: 0,
            questions: [
                ManagedQuestion(id: "q2-1", text: "What does OOP stand for?",
                             options: ["Object-Oriented Programming", "Ordered Output Process", "Open Online Platform"], correctIndex: 0),
                ManagedQuestion(id: "q2-2", text: "Which keyword makes a class inherit from another in Swift?",
                             options: ["extends", "inherits", "A colon after the class name", "implements"], correctIndex: 2)
            ]
        ),
        ManagedQuiz(
            id: "q3", title: "Gulf Capitals", category: "General Knowledge", creatorName: "Huda S.",
            status: .active, challenges: 2, reports: 0,
            questions: [
                ManagedQuestion(id: "q3-1", text: "What is the capital of Qatar?",
                             options: ["Doha", "Muscat", "Abu Dhabi"], correctIndex: 0),
                ManagedQuestion(id: "q3-2", text: "What is the capital of Oman?",
                             options: ["Kuwait City", "Muscat", "Riyadh"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q4", title: "Football Basics", category: "Sports", creatorName: "Ali M.",
            status: .active, challenges: 1, reports: 0,
            questions: [
                ManagedQuestion(id: "q4-1", text: "How many players are on the pitch for one team?",
                             options: ["9", "10", "11", "12"], correctIndex: 2),
                ManagedQuestion(id: "q4-2", text: "How long is a standard football match?",
                             options: ["60 minutes", "90 minutes", "120 minutes"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q5", title: "Meme Quiz", category: "Entertainment", creatorName: "Yousif K.",
            status: .reported, challenges: 1, reports: 4,
            questions: [
                ManagedQuestion(id: "q5-1", text: "Which dog is the face of a famous meme?",
                             options: ["Doge", "Rex", "Buddy"], correctIndex: 0),
                ManagedQuestion(id: "q5-2", text: "What is a \"rickroll\"?",
                             options: ["A dance", "A surprise music video link", "A card game"], correctIndex: 1)
            ]
        ),
        ManagedQuiz(
            id: "q6", title: "Old Trivia Night", category: "General Knowledge", creatorName: "Sarah A.",
            status: .removed, challenges: 0, reports: 2,
            questions: [
                ManagedQuestion(id: "q6-1", text: "How many continents are there?",
                             options: ["5", "6", "7"], correctIndex: 2)
            ]
        )
    ]
}
