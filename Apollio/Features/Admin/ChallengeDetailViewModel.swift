//
//  ChallengeDetailViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class ChallengeDetailViewModel {
    private(set) var challenge: ManagedChallenge?
    private(set) var loadFailed = false
    private(set) var isWorking = false
    private(set) var actionError: String?

    var isConfirmingDelete = false
    /// Becomes true after the challenge was deleted (the view then goes back to the list).
    private(set) var didDelete = false

    private let challengeID: String
    private let service: any AdminContentService

    init(challengeID: String, service: any AdminContentService) {
        self.challengeID = challengeID
        self.service = service
    }

    func load() async {
        do {
            challenge = try await service.fetchChallenge(id: challengeID)
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    func deleteChallenge() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await service.deleteChallenge(id: challengeID)
            didDelete = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
