//
//  ShareQuizViewModel.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// Logic for Share Your Quiz (Feature 16): gets the quiz's share code from the
/// shared QuizService (creating one the first time) and builds the share message.
@Observable
final class ShareQuizViewModel {
    private let quizService: any QuizService

    private(set) var quiz: Quiz
    var code: String? = nil
    var isLoading = false
    var errorMessage: String? = nil
    var showsCopiedToast = false

    init(quiz: Quiz, quizService: any QuizService) {
        self.quiz = quiz
        self.quizService = quizService
    }

    /// "Published · 12 questions"
    var detailsText: String {
        L("Published · \(quiz.questionCountText)")
    }

    /// The text sent with "Share via…".
    var shareMessage: String {
        guard let code else { return "" }
        return L("Play my quiz “\(quiz.title)” on Apollio! Use the code \(code) to open it.")
    }

    /// Loads the latest copy of the quiz, then its share code.
    /// Only published quizzes can be shared, because a code only opens published ones.
    func load() async {
        guard code == nil else { return }
        isLoading = true
        errorMessage = nil
        do {
            // The latest copy knows if the quiz already has a code, so we never make a second one.
            if let latest = try await quizService.quiz(id: quiz.id) {
                quiz = latest
            }
            if quiz.status == .published {
                code = try await quizService.shareCode(for: quiz)
            } else {
                errorMessage = L("Publish your quiz before sharing it.")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
