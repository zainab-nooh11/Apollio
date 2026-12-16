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

    // Challenges
    func fetchChallenges() async throws -> [ManagedChallenge]
    func fetchChallenge(id: String) async throws -> ManagedChallenge
    func deleteChallenge(id: String) async throws

    // Categories
    func fetchCategories() async throws -> [ManagedCategory]
    func fetchCategory(id: String) async throws -> ManagedCategory
    /// Adds the category, or updates it if the id already exists. Throws .duplicateName if another category has the same name.
    func saveCategory(_ category: ManagedCategory) async throws
    func deleteCategory(id: String) async throws
}

// MARK: - Demo implementation

/// Remembers every change while the app is running: suspend a user, edit a quiz, add a question...
/// and the other screens show it.
actor MockAdminContentService: AdminContentService {
    private var users = MockContentData.users
    private var quizzes = MockContentData.quizzes
    private var challenges = MockContentData.challenges
    private var categories = MockContentData.categories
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

    // MARK: Challenges

    func fetchChallenges() async throws -> [ManagedChallenge] {
        try await pause()
        return challenges
    }

    func fetchChallenge(id: String) async throws -> ManagedChallenge {
        try await pause()
        guard let challenge = challenges.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return challenge
    }

    func deleteChallenge(id: String) async throws {
        try await pause()
        guard challenges.contains(where: { $0.id == id }) else { throw AdminContentError.notFound }
        challenges.removeAll { $0.id == id }
    }

    // MARK: Categories

    func fetchCategories() async throws -> [ManagedCategory] {
        try await pause()
        return categories
    }

    func fetchCategory(id: String) async throws -> ManagedCategory {
        try await pause()
        guard let category = categories.first(where: { $0.id == id }) else { throw AdminContentError.notFound }
        return category
    }

    func saveCategory(_ category: ManagedCategory) async throws {
        try await pause()
        let nameTaken = categories.contains {
            $0.id != category.id && $0.name.localizedCaseInsensitiveCompare(category.name) == .orderedSame
        }
        if nameTaken { throw AdminContentError.duplicateName }

        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index] = category
        } else {
            categories.append(category)
        }
    }

    func deleteCategory(id: String) async throws {
        try await pause()
        guard categories.contains(where: { $0.id == id }) else { throw AdminContentError.notFound }
        categories.removeAll { $0.id == id }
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

    static let challenges: [ManagedChallenge] = [
        ManagedChallenge(id: "c1", name: "Bahrain Landmarks Night", hostName: "Noor H.", quizID: "q1",
                         quizTitle: "Bahrain Landmarks", visibility: .publicChallenge, state: .waiting,
                         joinCode: "BH4L7N", players: 12),
        ManagedChallenge(id: "c2", name: "IT8108 Revision", hostName: "Sarah A.", quizID: "q2",
                         quizTitle: "Intro to OOP", visibility: .privateChallenge, state: .waiting,
                         joinCode: "IT81R2", players: 8),
        ManagedChallenge(id: "c3", name: "Football Friday", hostName: "Ali M.", quizID: "q4",
                         quizTitle: "Football Basics", visibility: .publicChallenge, state: .live,
                         joinCode: "FB5F9D", players: 15),
        ManagedChallenge(id: "c4", name: "Late Night Trivia", hostName: "Yousif K.", quizID: "q5",
                         quizTitle: "Meme Quiz", visibility: .privateChallenge, state: .reported,
                         joinCode: "K7P2Q9", players: 6)
    ]

    static let categories: [ManagedCategory] = [
        ManagedCategory(id: "cat1", name: "General Knowledge", descriptionText: "Everyday trivia from many topics",
                        isVisibleToCreators: true, quizCount: 24, liveChallengeCount: 6),
        ManagedCategory(id: "cat2", name: "Bahrain Culture & History", descriptionText: "Quizzes about Bahrain and its past",
                        isVisibleToCreators: true, quizCount: 18, liveChallengeCount: 5),
        ManagedCategory(id: "cat3", name: "University Subjects", descriptionText: "Revision quizzes for university courses",
                        isVisibleToCreators: true, quizCount: 15, liveChallengeCount: 3),
        ManagedCategory(id: "cat4", name: "Sports", descriptionText: "Quizzes about sports and games",
                        isVisibleToCreators: true, quizCount: 9, liveChallengeCount: 0),
        ManagedCategory(id: "cat5", name: "Entertainment", descriptionText: "Movies, music, memes and more",
                        isVisibleToCreators: true, quizCount: 11, liveChallengeCount: 2),
        ManagedCategory(id: "cat6", name: "Language", descriptionText: "Vocabulary and grammar quizzes",
                        isVisibleToCreators: true, quizCount: 7, liveChallengeCount: 1)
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
