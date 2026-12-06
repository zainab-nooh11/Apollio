import Foundation
import Observation

/// Logic of the "Join private challenge" screen.
@Observable
@MainActor
final class JoinChallengeViewModel {
    /// Text typed in the code field.
    var code = ""
    private(set) var error: JoinError?
    private(set) var isLoading = false

    private let service: any PlayService

    init(service: any PlayService) { self.service = service }

    /// Figma: the button becomes "Try again" for every error except "code is required".
    var showsTryAgain: Bool {
        guard let error else { return false }
        return error != .required
    }

    var buttonTitle: String { showsTryAgain ? "Try again" : "Join challenge" }
    var fieldTitle: String { showsTryAgain ? "Challenge code" : "Join private challenge" }

    /// Clears the error as soon as the player edits the code.
    func codeChanged() { if error != nil { error = nil } }

    /// Tries to join. Returns the challenge on success, nil otherwise
    /// (or when the button was "Try again", which only resets the field).
    func submit() async -> Challenge? {
        if showsTryAgain {
            code = ""
            error = nil
            return nil
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let challenge = try await service.join(code: code)
            error = nil
            return challenge
        } catch let joinError as JoinError {
            error = joinError
        } catch {
            self.error = .unavailable
        }
        return nil
    }
}
