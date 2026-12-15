//
//  HostDashboardViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation
import Observation

@Observable
final class HostDashboardViewModel {
    private(set) var challenges: [Challenge] = []
    private(set) var hasLoaded = false
    private(set) var loadFailed = false

    private let service: any ChallengeService
    private let hostId: String

    init(service: any ChallengeService, hostId: String) {
        self.service = service
        self.hostId = hostId
    }

    /// nil until loaded, so the tiles show a placeholder instead of a misleading 0.
    func count(of status: Challenge.Status) -> Int? {
        hasLoaded ? challenges.count { $0.status == status } : nil
    }

    func load() async {
        do {
            challenges = try await service.challenges(hostedBy: hostId)
            loadFailed = false
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
            // The counts are a summary only; the actions still work.
            loadFailed = true
        }
    }
}
