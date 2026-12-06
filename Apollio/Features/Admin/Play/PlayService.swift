import Foundation

/// What the Play tab needs from outside.
/// The views never know where the data comes from: Create Quiz or the backend
/// provides a type that conforms to this protocol and replaces PreviewPlayService.
protocol PlayService: Sendable {
    /// Joins a private challenge by its code. Throws a JoinError when it fails.
    func join(code: String) async throws -> Challenge

    /// Public challenges shown in the Discover tab.
    func challenges() async throws -> [Challenge]

    /// Category names for the filter chips ("All" is added by the view model, it is a filter, not data).
    func categories() async throws -> [String]
}
