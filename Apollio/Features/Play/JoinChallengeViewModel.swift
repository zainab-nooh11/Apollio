import Foundation
import Observation
import FirebaseAuth

/// Handles joining a private challenge using its six-digit code.
@Observable
@MainActor
final class JoinChallengeViewModel {

    var code = ""

    private(set) var error: JoinError?
    private(set) var isLoading = false

    private let service: any PlayerChallengeService

    // Keeps compatibility with the existing JoinChallengeView.
    init(service: any PlayService) {
        self.service = PlayDependencies.playerService
    }

    init(playerService: any PlayerChallengeService) {
        self.service = playerService
    }

    var showsTryAgain: Bool {
        guard let error else { return false }
        return error != .required
    }

    var buttonTitle: String {
        showsTryAgain ? "Try again" : "Join challenge"
    }

    var fieldTitle: String {
        showsTryAgain ? "Challenge code" : "Join private challenge"
    }

    func codeChanged() {
        if error != nil {
            error = nil
        }
    }

    func submit() async -> Challenge? {

        if showsTryAgain {
            code = ""
            error = nil
            return nil
        }

        let cleanCode = code.filter(\.isNumber)

        guard cleanCode.count == 6 else {
            error = .required
            return nil
        }

        isLoading = true
        defer { isLoading = false }

        let user = Auth.auth().currentUser

        let playerName =
            user?.displayName
            ?? user?.email?.components(separatedBy: "@").first
            ?? "Player"

        do {
            let challenge = try await service.join(
                code: cleanCode,
                playerName: playerName
            )

            error = nil
            return challenge

        } catch let serviceError as ServiceError {

            switch serviceError {
            case .notFound:
                error = .notFound

            case .permissionDenied:
                error = .started

            case .network:
                error = .unavailable

            default:
                error = .unavailable
            }

        } catch {
            self.error = .unavailable
        }

        return nil
    }
}
