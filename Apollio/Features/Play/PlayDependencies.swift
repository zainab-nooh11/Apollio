import Foundation

/// Single place that decides which PlayService the app uses.
/// LocalPlayService reads the quizzes published from Create Quiz.
/// To use the sample data instead, change it to PreviewPlayService().
enum PlayDependencies {
    static let service: any PlayService = LocalPlayService()
}
