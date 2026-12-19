//
//  CreateQuizHomeViewModel.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// Logic for the Create Quiz home screen: counts the user's own quizzes
/// for the three stat cards.
@Observable
final class CreateQuizHomeViewModel {
    private(set) var totalCount: Int? = nil
    private(set) var draftCount: Int? = nil
    private(set) var publishedCount: Int? = nil

    /// "12", or "–" while loading or when the numbers couldn't load.
    func text(for count: Int?) -> String {
        count.map(String.init) ?? "–"
    }

    /// Loads the user's quizzes and counts them by status.
    func load(quizService: any QuizService, ownerId: String?) async {
        guard let ownerId, !ownerId.isEmpty else { return }
        do {
            let quizzes = try await quizService.quizzes(ownedBy: ownerId)
            totalCount = quizzes.count
            draftCount = quizzes.filter { $0.status == .draft }.count
            publishedCount = quizzes.filter { $0.status == .published }.count
        } catch {
            // Keep the cards showing "–". The rest of the screen still works.
        }
    }
}
