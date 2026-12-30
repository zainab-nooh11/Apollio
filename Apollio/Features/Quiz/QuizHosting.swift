//
//  QuizHosting.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// English or Arabic, following the app's language. For new quiz texts that
/// aren't in the shared Arabic list yet.
@MainActor
func quizText(_ english: String, _ arabic: String) -> String {
    Localizer.shared.language == .arabic ? arabic : english
}

/// Starts a new challenge with a quiz, using Zainab's host flow (Feature 2):
/// it switches to the Home tab and opens Challenge Settings with this quiz.
@MainActor
enum QuizHosting {
    static func startChallenge(with quiz: Quiz, services: AppServices, host: AppUser?,
                               navigator: HostNavigator, selectTab: SelectTabAction) async {
        guard let host else { return }

        // The challenge shows the category's name: the typed one for Other,
        // otherwise looked up (empty if it can't load).
        let categoryName: String
        if quiz.categoryId == QuizDraft.otherCategoryId,
           let custom = quiz.customCategory, !custom.isEmpty {
            categoryName = custom
        } else {
            let categories = (try? await services.categories.categories()) ?? []
            categoryName = categories.first { $0.id == quiz.categoryId }?.name ?? ""
        }

        // A new, unsaved challenge, the same way Select a Quiz makes one.
        let challenge = Challenge(id: services.challenges.newChallengeID(), quiz: quiz,
                                  categoryName: categoryName, host: host)

        // Home tab: Host Dashboard, then Challenge Settings on top of it.
        navigator.returnToDashboard()
        navigator.push(.settings(challenge))
        selectTab(.home)
    }
}
