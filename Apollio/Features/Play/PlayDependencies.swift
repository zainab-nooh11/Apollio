import Foundation

/// Single place that decides which PlayService the app uses.
/// When the backend is ready, replace PreviewPlayService() with the real service.
enum PlayDependencies {
    static let service: any PlayService = PreviewPlayService()
}
