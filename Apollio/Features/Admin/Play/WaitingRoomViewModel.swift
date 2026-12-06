import Foundation
import Observation

/// Logic of the waiting room: live player list, "I'm ready" and waiting for the host.
@Observable
@MainActor
final class WaitingRoomViewModel {
    let challenge: Challenge

    private(set) var participants: [Participant] = []
    /// Becomes true when the host starts the challenge.
    private(set) var hasStarted = false
    private(set) var errorMessage: String?

    private let service: any PlayService
    private var listenTask: Task<Void, Never>?
    private var startTask: Task<Void, Never>?

    init(challenge: Challenge, service: any PlayService) {
        self.challenge = challenge
        self.service = service
    }

    // MARK: Derived state for the view

    var readyCount: Int { participants.filter(\.isReady).count }
    var allReady: Bool { !participants.isEmpty && readyCount == participants.count }
    var meReady: Bool { participants.first(where: \.isMe)?.isReady ?? false }
    /// The button works only after the list loaded and the user is not ready yet.
    var canPressReady: Bool { participants.contains(where: \.isMe) && !meReady }
    var buttonTitle: String { meReady ? "Ready" : "I'm ready" }

    var subtitle: String {
        allReady ? "Everyone is ready"
                 : "\(challenge.questionCount) questions · \(challenge.isPublic ? "Public" : "Private")"
    }

    // MARK: Lifecycle

    /// Starts listening to the player list and waits for the host to start.
    func start() {
        guard listenTask == nil else { return }

        listenTask = Task { [weak self, service, challenge] in
            for await list in service.participants(for: challenge) {
                self?.participants = list
            }
        }

        startTask = Task { [weak self, service, challenge] in
            await service.challengeStarted(challenge)
            guard !Task.isCancelled else { return }
            self?.hasStarted = true
        }
    }

    /// Stops listening (called when the screen disappears).
    func stop() {
        listenTask?.cancel()
        startTask?.cancel()
        listenTask = nil
        startTask = nil
    }

    // MARK: Actions

    func imReady() {
        Task {
            do {
                try await service.setReady(in: challenge)
                errorMessage = nil
            } catch {
                errorMessage = "Couldn't update your status. Try again."
            }
        }
    }
}
