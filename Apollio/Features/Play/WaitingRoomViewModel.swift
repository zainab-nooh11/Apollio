
import Foundation
import Observation

@Observable
@MainActor
final class WaitingRoomViewModel {

    let challenge: Challenge

    private(set) var participants: [Participant] = []
    private(set) var hasStarted = false
    private(set) var errorMessage: String?
    private(set) var isLoading = true

    private let service: any PlayerChallengeService

    private var participantsTask: Task<Void, Never>?
    private var challengeTask: Task<Void, Never>?

    init(
        challenge: Challenge,
        service: any PlayerChallengeService
    ) {
        self.challenge = challenge
        self.service = service
    }

    // MARK: - Player Status

    var readyCount: Int {
        participants.filter { $0.isReady }.count
    }

    var allReady: Bool {
        !participants.isEmpty &&
        participants.allSatisfy { $0.isReady }
    }

    var meReady: Bool {
        participants.first {
            $0.id == service.playerID
        }?.isReady ?? false
    }

    var canPressReady: Bool {
        !meReady && !hasStarted
    }

    var buttonTitle: String {
        meReady ? "Ready!" : "I'm Ready"
    }

    var subtitle: String {
        "\(readyCount) / \(participants.count) players ready"
    }

    // MARK: - Listening

    func start() {
        guard participantsTask == nil && challengeTask == nil else {
            return
        }

        isLoading = true
        listenToParticipants()
        listenToChallenge()
    }

    private func listenToParticipants() {
        participantsTask = Task { [weak self, service, challenge] in
            do {
                for try await updatedParticipants in
                    service.participantUpdates(for: challenge.id) {

                    guard !Task.isCancelled else { return }

                    self?.participants = updatedParticipants
                    self?.isLoading = false
                }
            } catch {
                guard !Task.isCancelled else { return }

                self?.errorMessage = "Couldn't load the players."
                self?.isLoading = false
            }
        }
    }

    private func listenToChallenge() {
        challengeTask = Task { [weak self, service, challenge] in
            do {
                for try await updatedChallenge in
                    service.challengeUpdates(for: challenge.id) {

                    guard !Task.isCancelled else { return }

                    switch updatedChallenge.status {

                    case .live:
                        self?.hasStarted = true
                        self?.isLoading = false

                    case .completed:
                        self?.errorMessage =
                            "This challenge has already ended."

                    case .removed:
                        self?.errorMessage =
                            "This challenge has been removed."

                    case .draft, .waiting:
                        break
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }

                self?.errorMessage = "Couldn't connect to the challenge."
                self?.isLoading = false
            }
        }
    }

    // MARK: - Ready

    func imReady() async {
        guard canPressReady else { return }

        errorMessage = nil

        do {
            try await service.setReady(in: challenge.id)
        } catch {
            errorMessage =
                "Couldn't update your ready status. Please try again."
        }
    }

    // MARK: - Stop

    func stop() {
        participantsTask?.cancel()
        participantsTask = nil

        challengeTask?.cancel()
        challengeTask = nil
    }
}
