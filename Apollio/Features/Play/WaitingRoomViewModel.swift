import Foundation
import Observation

/// Logic of the waiting room: live player list, "I'm ready" and waiting for the host.
@Observable
@MainActor
final class WaitingRoomViewModel {

    let challenge: Challenge

    private(set) var participants: [Participant] = []
    private(set) var hasStarted = false
    private(set) var errorMessage: String?
    private(set) var isLoading = true
    /// True while the "I'm ready" request is being sent.
    private(set) var isSettingReady = false
    private(set) var shouldReturnToPlay = false

    private let service: any PlayerChallengeService
    /// Sound or notification when the host starts (Core/Services/ChallengeAlertService.swift).
    private let alerts: any ChallengeAlertService

    private var participantsTask: Task<Void, Never>?
    private var challengeTask: Task<Void, Never>?
    private var timeoutTask: Task<Void, Never>?

    /// "I'm ready" reached the server, but the live list hasn't shown it yet.
    private var readySent = false
    /// The player was already removed from the room (or the room is gone): never remove twice.
    private var hasLeftRoom = false

    private static let connectionMessage =
        "Couldn't load the players. Check your connection and try again."
    private static let loadTimeoutSeconds = 10

    init(
        challenge: Challenge,
        service: any PlayerChallengeService,
        alerts: (any ChallengeAlertService)? = nil
    ) {
        self.challenge = challenge
        self.service = service
        self.alerts = alerts ?? LocalChallengeAlertService.shared
    }

    // MARK: - Player Status

    var readyCount: Int {
        participants.filter(\.isReady).count
    }

    var allReady: Bool {
        !participants.isEmpty && participants.allSatisfy(\.isReady)
    }

    var meReady: Bool {
        participants.first(where: \.isMe)?.isReady ?? false
    }

    /// The button works only after the list loaded and the player is not ready yet.
    var canPressReady: Bool {
        participants.contains(where: \.isMe)
            && !meReady
            && !readySent
            && !isSettingReady
            && !hasStarted
    }

    /// Show a spinner inside the Ready button (while sending, or waiting for the list to confirm).
    var isReadyLoading: Bool {
        isSettingReady || (readySent && !meReady)
    }

    var buttonTitle: String {
        meReady ? "Ready!" : "I'm Ready"
    }

    /// "Public · Bahrain History". The ready count is shown above the player list.
    var subtitle: String {
        [L(challenge.isPublic ? "Public" : "Private"), challenge.category]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: - Listening

    func start() {
        guard participantsTask == nil, challengeTask == nil else { return }

        isLoading = true
        alerts.beginWaiting(for: challenge.name)

        listenToParticipants()
        listenToChallenge()
        startLoadTimeout()
    }

    /// "Try again" after a connection problem.
    func retry() {
        stop()
        errorMessage = nil
        start()
    }

    private func listenToParticipants() {

        participantsTask = Task { [weak self, service, challenge] in
            do {
                for try await updatedParticipants in
                    service.participantUpdates(for: challenge.id) {

                    guard !Task.isCancelled else { return }
                    guard let self else { return }

                    self.participants = updatedParticipants
                    self.isLoading = false

                    if self.errorMessage == WaitingRoomViewModel.connectionMessage {
                        self.errorMessage = nil
                    }
                }

            } catch {
                guard !Task.isCancelled else { return }
                guard let self else { return }

                if self.isNotFound(error) {
                    self.handleDeletedChallenge()
                } else {
                    self.errorMessage = "Couldn't load the players."
                    self.isLoading = false
                }
            }
        }
    }

    private func listenToChallenge() {

        challengeTask = Task { [weak self, service, challenge] in
            do {
                for try await updatedChallenge in
                    service.challengeUpdates(for: challenge.id) {

                    guard !Task.isCancelled else { return }
                    guard let self else { return }

                    switch updatedChallenge.status {

                    case .live:
                        if !self.hasStarted {
                            self.hasStarted = true
                            self.alerts.challengeStarted()
                        }
                        self.isLoading = false
                        self.timeoutTask?.cancel()

                        // Once the game starts the player list is no longer needed.
                        self.stopParticipantsListening()

                    case .completed:
                        self.errorMessage = "This challenge has already ended."
                        self.isLoading = false

                    case .removed:
                        self.errorMessage = "This challenge has been removed."
                        self.isLoading = false
                        self.hasLeftRoom = true
                        self.shouldReturnToPlay = true
                        self.stop()

                    case .draft, .waiting:
                        self.isLoading = false
                    }
                }

            } catch {
                guard !Task.isCancelled else { return }
                guard let self else { return }

                if self.isNotFound(error) {
                    self.handleDeletedChallenge()
                } else {
                    self.errorMessage = "Couldn't connect to the challenge."
                    self.isLoading = false
                }
            }
        }
    }

    /// Offline, Firestore doesn't throw, it just waits. After a few seconds with
    /// no players, show a clear connection message instead of an empty room.
    private func startLoadTimeout() {
        timeoutTask?.cancel()

        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(WaitingRoomViewModel.loadTimeoutSeconds))

            guard !Task.isCancelled, let self else { return }

            if self.participants.isEmpty && self.errorMessage == nil {
                self.errorMessage = WaitingRoomViewModel.connectionMessage
                self.isLoading = false
            }
        }
    }

    // MARK: - Ready

    func imReady() async {

        guard canPressReady else { return }

        errorMessage = nil
        isSettingReady = true
        defer { isSettingReady = false }

        do {
            try await service.setReady(in: challenge.id)
            readySent = true

            // Stop the spinner first: the permission dialog waits for the player.
            isSettingReady = false
            await alerts.requestPermission()

        } catch {
            if case .network? = error as? ServiceError {
                errorMessage = "Check your connection and try again."
            } else {
                errorMessage = "Couldn't update your ready status. Please try again."
            }
        }
    }

    // MARK: - Leave

    /// The player went back from the waiting room (not because the game started):
    /// delete their player document and lower the player count, so the host's
    /// lobby and the count update. The service does both in one batch.
    func leaveRoom() async {
        guard !hasStarted, !hasLeftRoom else { return }
        hasLeftRoom = true

        do {
            try await service.leave(challenge)
        } catch {
            // The screen is already closing; there is nothing useful to show.
        }
    }

    // MARK: - Deleted Challenge

    private func handleDeletedChallenge() {
        // The room no longer exists, so there is nothing to leave.
        hasLeftRoom = true
        errorMessage = "The host deleted this challenge."
        isLoading = false
        shouldReturnToPlay = true
        stop()
    }

    private func isNotFound(_ error: Error) -> Bool {
        guard let serviceError = error as? ServiceError else {
            return false
        }

        if case .notFound = serviceError {
            return true
        }

        return false
    }

    // MARK: - Stop Listening

    private func stopParticipantsListening() {
        participantsTask?.cancel()
        participantsTask = nil
    }

    func stop() {
        stopParticipantsListening()

        challengeTask?.cancel()
        challengeTask = nil

        timeoutTask?.cancel()
        timeoutTask = nil

        alerts.endWaiting()
    }
}
