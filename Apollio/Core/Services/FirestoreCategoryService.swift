//
//  FirestoreCategoryService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// CategoryService backed by Firestore: categories/{id}.
final class FirestoreCategoryService: CategoryService {
    private let db = Firestore.firestore()
    private var categories: CollectionReference { db.collection("categories") }

    func categories() async throws -> [QuizCategory] {
        try await ServiceError.wrap {
            let snapshot = try await categories.getDocuments()
            return FirestoreCoding.decodeAll(QuizCategory.self, from: snapshot)
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    func save(_ category: QuizCategory) async throws -> QuizCategory {
        try await ServiceError.wrap {
            let reference = category.id.isEmpty ? categories.document() : categories.document(category.id)
            let saved = QuizCategory(id: reference.documentID, name: category.name, description: category.description,
                                     isVisible: category.isVisible, isBahrain: category.isBahrain)
            try await reference.setData(try FirestoreCoding.encode(saved))
            return saved
        }
    }

    func delete(id: String) async throws {
        try await ServiceError.wrap {
            try await categories.document(id).delete()
        }
    }

    /// Uses a count query: Firestore counts on the server and bills one read per 1,000 quizzes.
    func quizCount(inCategory id: String) async throws -> Int {
        try await ServiceError.wrap {
            let query = db.collection("quizzes").whereField("categoryId", isEqualTo: id)
            let snapshot = try await query.count.getAggregation(source: .server)
            return snapshot.count.intValue
        }
    }
}
