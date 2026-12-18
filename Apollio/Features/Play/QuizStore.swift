import Foundation

// MARK: - Published quiz (what Create Quiz saves and Play reads)

struct PublishedQuestion: Hashable, Sendable, Codable {
    let id: String
    var text: String
    var options: [String]
    /// Index of the correct option inside `options`.
    var correctIndex: Int
}

struct PublishedQuiz: Identifiable, Hashable, Sendable, Codable {
    let id: String
    var title: String
    var details: String
    var category: String
    /// "Easy", "Medium" or "Hard", chosen by the quiz creator.
    var difficulty: String
    var secondsPerQuestion: Int?
    var isPublic: Bool
    var shuffleQuestions: Bool
    var shuffleAnswers: Bool
    /// 6-digit join code, for example "274819".
    var code: String
    var questions: [PublishedQuestion]
    
    /// Code formatted for display, for example "274 819".
    var displayCode: String { "\(code.prefix(3)) \(code.suffix(3))" }
    
    /// The same quiz as the Play tab sees it.
    var asChallenge: Challenge {
        Challenge(id: id, title: title, code: code, category: category,
                  questionCount: questions.count, players: 1, maxPlayers: 30,
                  secondsPerQuestion: secondsPerQuestion, isPublic: isPublic)
                  }
    
    // MARK: - Store
    
    /// Keeps every published quiz and saves them in a JSON file on the device.
    /// Create Quiz writes to it (publish), Play reads from it.
    @MainActor
    final class QuizStore {
        static let shared = QuizStore()
        
        private(set) var quizzes: [PublishedQuiz] = []
        private let fileURL: URL
        
        private init() {
            let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            fileURL = folder.appendingPathComponent("published_quizzes.json")
            load()
        }
        
        /// Saves a quiz from the Create Quiz draft. Returns nil when the draft has no questions.
        func publish(_ draft: QuizDraft) -> PublishedQuiz? {
            guard !draft.questions.isEmpty else { return nil }
            
            let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let quiz = PublishedQuiz(
                id: UUID().uuidString,
                title: title.isEmpty ? "Untitled quiz" : title,
                details: draft.details,
                category: draft.category ?? "General",
                difficulty: draft.difficulty,
                secondsPerQuestion: Self.seconds(from: draft.timePerQuestion),
                isPublic: draft.visibility == "Public",
                shuffleQuestions: draft.shuffleQuestions,
                shuffleAnswers: draft.shuffleAnswers,
                code: makeCode(),
                // For now the first option (A) is the correct answer, same rule as Create Quiz.
                questions: draft.questions.map {
                    PublishedQuestion(id: UUID().uuidString, text: $0.text, options: $0.options, correctIndex: 0)
                }
            )
            quizzes.append(quiz)
            save()
            return quiz
        }
        
        // MARK: Private
        
        /// "20s" becomes 20. "None" becomes nil (no time limit).
        private static func seconds(from text: String) -> Int? {
            Int(text.replacingOccurrences(of: "s", with: ""))
        }
        
        private func makeCode() -> String {
            while true {
                let code = String(Int.random(in: 100_000...999_999))
                if !quizzes.contains(where: { $0.code == code }) { return code }
            }
        }
        
        private func load() {
            guard let data = try? Data(contentsOf: fileURL),
                  let saved = try? JSONDecoder().decode([PublishedQuiz].self, from: data) else { return }
            quizzes = saved
        }
        
        private func save() {
            guard let data = try? JSONEncoder().encode(quizzes) else { return }
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
