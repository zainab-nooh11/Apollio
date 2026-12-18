import Foundation

/// Single place that decides which PlayService the app uses.
/// Preview = sample data. Switch to LocalPlayService() once Create Quiz publishes real quizzes.
enum PlayDependencies {
    static let service: any PlayService = PreviewPlayService()
}
