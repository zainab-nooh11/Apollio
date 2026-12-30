import Foundation
import Observation

/// Handles joining a private challenge using a six-character code.
@Observable
@MainActor
final class JoinChallengeViewModel {

    var code = ""
    private(set) var error: JoinError?
    private(set) var isLoading = false

    private let service: any PlayerChallengeService
    private let playerName: String

    init(service: any PlayerChallengeService, playerName: String) {
        self.service = service
        self.playerName = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var showsTryAgain: Bool { error != nil && error != .required }
    var buttonTitle: String { showsTryAgain ? "Try again" : "Join challenge" }
    var fieldTitle: String { showsTryAgain ? "Challenge code" : "Join private challenge" }

    func codeChanged() {
        if error != nil { error = nil }
    }

    private func normalizedCode(_ value: String) -> String {
        String(value.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
    }

    func submit() async -> Challenge? {
        if showsTryAgain {
            code = ""
            error = nil
            return nil
        }

        let cleanCode = normalizedCode(code)
        code = cleanCode

        guard cleanCode.count == 6 else {
            error = .required
            return nil
        }
        guard !playerName.isEmpty else {
            error = .unavailable
            return nil
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let challenge = try await service.join(code: cleanCode, playerName: playerName)
            error = nil
            code = ""   // So it can't be sent again after coming back.
            return challenge
        } catch let joinError as JoinError {
            error = joinError
        } catch let serviceError as ServiceError {
            switch serviceError {
            case .notFound: error = .notFound
            case .network: error = .unavailable
            default: error = .unavailable
            }
        } catch {
            self.error = .unavailable
        }
        return nil
    }
}
