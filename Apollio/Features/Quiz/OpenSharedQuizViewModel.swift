//
//  OpenSharedQuizViewModel.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import Foundation
import Observation

/// Open a Shared Quiz: finds a published quiz from the code a friend sent
/// (Feature 16). Works for private quizzes too, because the code is the key.
@Observable
final class OpenSharedQuizViewModel {
    /// What the user typed.
    var code = ""
    /// The quiz found for the code, shown under the field.
    private(set) var quiz: Quiz?
    private(set) var isSearching = false
    private(set) var errorMessage: String?

    private let quizService: any QuizService

    init(quizService: any QuizService) {
        self.quizService = quizService
    }

    /// The code in capitals, letters and digits only, at most 6 (spaces are ignored).
    var cleanedCode: String {
        String(code.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
    }

    /// The search button works once 6 characters are typed.
    var canSearch: Bool {
        cleanedCode.count == 6 && !isSearching
    }

    /// Called while typing: keeps at most 6 characters and hides the old
    /// message and quiz, which were for the code typed before.
    func codeDidChange() {
        if code.count > 6 {
            code = String(code.prefix(6))
        }
        errorMessage = nil
        quiz = nil
    }

    func search() async {
        errorMessage = nil
        quiz = nil

        let entered = cleanedCode
        guard CodeGenerator.isShareCode(entered) else {
            errorMessage = quizText("Quiz codes have 6 letters and numbers, like K7QM2P.",
                                    "رمز الاختبار من 6 أحرف وأرقام، مثل K7QM2P.")
            return
        }

        isSearching = true
        do {
            if let found = try await quizService.quiz(shareCode: entered), found.status == .published {
                quiz = found
            } else {
                errorMessage = quizText("No published quiz has this code. Check it and try again.",
                                        "لا يوجد اختبار منشور بهذا الرمز. تحقق منه وحاول مرة أخرى.")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isSearching = false
    }
}
