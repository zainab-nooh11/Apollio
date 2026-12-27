//
//  MockQuizService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// In-memory QuizService for previews, and for running without GoogleService-Info.plist.
/// Changes last until the app is closed.
final class MockQuizService: QuizService {
    private var stored: [String: Quiz]

    init(quizzes: [Quiz] = Quiz.samples) {
        stored = Dictionary(uniqueKeysWithValues: quizzes.map { ($0.id, $0) })
    }

    func newQuizID() -> String { UUID().uuidString }

    func quiz(id: String) async throws -> Quiz? { stored[id] }

    func quiz(shareCode: String) async throws -> Quiz? {
        let code = InputValidator.trimmed(shareCode).uppercased()
        return stored.values.first { $0.shareCode == code && $0.status == .published }
    }

    func quizzes(ownedBy ownerId: String) async throws -> [Quiz] {
        newestFirst(stored.values.filter { $0.ownerId == ownerId })
    }

    func quizCount(ownedBy ownerId: String) async throws -> Int {
        stored.values.count { $0.ownerId == ownerId }
    }

    func updateOwnerName(_ name: String, ownedBy ownerId: String) async throws {
        for (id, quiz) in stored where quiz.ownerId == ownerId { stored[id]?.ownerName = name }
    }

    func publicQuizzes() async throws -> [Quiz] {
        newestFirst(stored.values.filter { $0.visibility == .public && $0.status == .published })
    }

    func create(_ quiz: Quiz) async throws {
        var quiz = quiz
        quiz.createdAt = .now
        quiz.updatedAt = .now
        stored[quiz.id] = quiz
    }

    func update(_ quiz: Quiz) async throws {
        guard let old = stored[quiz.id] else { throw ServiceError.notFound }
        var quiz = quiz
        quiz.ownerId = old.ownerId
        quiz.playCount = old.playCount
        quiz.reportCount = old.reportCount
        quiz.createdAt = old.createdAt
        quiz.shareCode = old.shareCode
        quiz.updatedAt = .now
        stored[quiz.id] = quiz
    }

    func delete(_ quiz: Quiz) async throws {
        stored[quiz.id] = nil
    }

    func shareCode(for quiz: Quiz) async throws -> String {
        if let code = stored[quiz.id]?.shareCode { return code }
        let code = CodeGenerator.shareCode()
        stored[quiz.id]?.shareCode = code
        return code
    }

    private func newestFirst(_ quizzes: [Quiz]) -> [Quiz] {
        quizzes.sorted { ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast) }
    }
}

extension Quiz {
    /// Sample data for previews and the mock service. Owner "player-001" is the mock player.
    static let samples: [Quiz] = [
        Quiz(id: "quiz-bahrain", ownerId: "player-001", ownerName: "Alex Kareem",
             title: "Discover Bahrain", description: "History and landmarks of Bahrain.",
             categoryId: "bahrain-history", difficulty: .easy, secondsPerQuestion: 20,
             status: .published,
             questions: [
                Question(text: "What is the capital of Bahrain?", options: ["Manama", "Muharraq", "Riffa", "Isa Town"], correctIndex: 0),
                Question(type: .trueFalse, text: "Qal'at al-Bahrain is a UNESCO World Heritage Site.", options: ["True", "False"], correctIndex: 0)
             ],
             shareCode: "BH7K2Q", updatedAt: .now),
        Quiz(id: "quiz-science", ownerId: "player-002", ownerName: "Sara Ali",
             title: "Space Basics", categoryId: "science", difficulty: .medium,
             status: .published,
             questions: [
                Question(text: "Which planet is known as the Red Planet?", options: ["Venus", "Mars", "Jupiter"], correctIndex: 1)
             ],
             updatedAt: .now.addingTimeInterval(-3600))
    ]
}
