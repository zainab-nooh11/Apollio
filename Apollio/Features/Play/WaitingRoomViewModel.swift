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
    /// Sound or notification when the host starts (shared, Core/Services/ChallengeAlertService.swift).
    private let alerts: any ChallengeAlertService
    private var listenTask: Task<Void, Never>?
    private var startTask: Task<Void, Never>?

    init(challenge: Challenge, service: any PlayService,
         alerts: (any ChallengeAlertService)? = nil) {
        self.challenge = challenge
        self.service = service
        self.alerts = alerts ?? LocalChallengeAlertService.shared
    }

    // MARK: Derived state for the view

    var readyCount: Int { participants.filter(\.isReady).count }
    var allReady: Bool { !participants.isEmpty && readyCount == participants.count }
    var meReady: Bool { participants.first(where: \.isMe)?.isReady ?? false }
    /// The button works only after the list loaded and the user is not ready yet.
    var canPressReady: Bool { participants.contains(where: \.isMe) && !meReady }
    var buttonTitle: String { meReady ? "Ready" : "I'm ready" }

    var subtitle: String {
        allReady ? "Everyone is ready" : "\(challenge.questionCount) questions"
    }

    // MARK: Lifecycle

    /// Starts listening to the player list and waits for the host to start.
    func start() {
        guard listenTask == nil else { return }
        alerts.beginWaiting(for: challenge.name)

        listenTask = Task { [weak self, service, challenge] in
            for await list in service.participants(for: challenge) {
                self?.participants = list
            }
        }

        startTask = Task { [weak self, service, challenge, alerts] in
            await service.challengeStarted(challenge)
            guard !Task.isCancelled else { return }
            self?.hasStarted = true
            alerts.challengeStarted()
        }
    }

    /// Stops listening (called when the screen disappears).
    func stop() {
        listenTask?.cancel()
        startTask?.cancel()
        listenTask = nil
        startTask = nil
        alerts.endWaiting()
    }

    // MARK: Actions

    func imReady() {
        Task {
            do {
                try await service.setReady(in: challenge)
                errorMessage = nil
                await alerts.requestPermission()
            } catch {
                errorMessage = "Couldn't update your status. Try again."
            }
        }
    }
}
