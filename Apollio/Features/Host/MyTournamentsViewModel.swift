//
//  MyTournamentsViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import Foundation
import Observation

@Observable
final class MyTournamentsViewModel {
    private(set) var tournaments: [Tournament] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?

    private let service: any TournamentHostService
    private let hostId: String

    init(service: any TournamentHostService, hostId: String) {
        self.service = service
        self.hostId = hostId
    }

    /// "2 tournaments"
    var subtitle: String? {
        guard hasLoaded else { return nil }
        return L("\(tournaments.count) tournament\(tournaments.count == 1 ? "" : "s")")
    }

    func load() async {
        if !hasLoaded { isLoading = true }
        defer { isLoading = false }
        do {
            tournaments = try await service.tournaments(hostedBy: hostId)
            errorMessage = nil
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
