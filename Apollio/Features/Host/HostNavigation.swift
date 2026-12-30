//
//  HostNavigation.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI
import Observation

/// Screens of the host flow (Features 2–4), pushed on the Home tab's NavigationStack.
enum HostRoute: Hashable {
    case dashboard
    case myChallenges
    case drafts
    case selectQuiz
    /// New (unsaved) challenge or a draft.
    case settings(Challenge)
    case lobby(Challenge)
    case live(Challenge)
    case results(Challenge)
    case tournaments
    case createTournament
    case tournament(Tournament)

    /// Where "View challenge" goes for each status (Design Document p.25).
    static func destination(for challenge: Challenge) -> HostRoute? {
        switch challenge.status {
        case .draft:     .settings(challenge)
        case .waiting:   .lobby(challenge)
        case .live:      .live(challenge)
        case .completed: .results(challenge)
        case .removed:   nil
        }
    }
}

/// The Home tab's navigation path, so host screens can jump back to My Challenges
/// after saving a draft or opening a lobby instead of stacking screens.
@Observable
final class HostNavigator {
    var path: [HostRoute] = []

    func push(_ route: HostRoute) {
        path.append(route)
    }

    /// Goes back to My Challenges (adding it if the flow started elsewhere),
    /// then optionally opens `route` on top of it.
    func returnToMyChallenges(then route: HostRoute? = nil) {
        goBack(to: .myChallenges, then: route)
    }

    /// Same, for My Tournaments.
    func returnToMyTournaments(then route: HostRoute? = nil) {
        goBack(to: .tournaments, then: route)
    }

    /// The tournament the host opened this challenge from, if any.
    func openTournament(with challengeId: String) -> Tournament? {
        path.lazy.compactMap { route -> Tournament? in
            guard case .tournament(let tournament) = route, tournament.includes(challengeId: challengeId) else { return nil }
            return tournament
        }.last
    }

    /// Goes back to the tournament's details, which reload when they appear.
    func returnToTournament(_ tournament: Tournament) {
        let index = path.lastIndex { route in
            if case .tournament(let open) = route { open.id == tournament.id } else { false }
        }
        if let index {
            path = Array(path[...index])
        } else {
            returnToMyTournaments(then: .tournament(tournament))
        }
    }

    func returnToDashboard() {
        path = path.firstIndex(of: .dashboard).map { Array(path[...$0]) } ?? [.dashboard]
    }

    private func goBack(to list: HostRoute, then route: HostRoute?) {
        var newPath: [HostRoute]
        if let index = path.firstIndex(of: list) {
            newPath = Array(path[...index])
        } else {
            let dashboard = path.firstIndex(of: .dashboard).map { Array(path[...$0]) } ?? [.dashboard]
            newPath = dashboard + [list]
        }
        if let route { newPath.append(route) }
        path = newPath
    }

    /// Replaces the current screen, e.g. the lobby with the live challenge once it starts,
    /// so Back doesn't return to a lobby that has closed.
    func replaceTop(with route: HostRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }
}

extension View {
    /// Registers the host screens. Apply once, to the root of the NavigationStack.
    func hostDestinations() -> some View {
        navigationDestination(for: HostRoute.self) { HostDestinationView(route: $0) }
    }
}

/// Builds each host screen with the shared services.
private struct HostDestinationView: View {
    let route: HostRoute

    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session

    private var hostId: String { session.currentUser?.id ?? "" }

    var body: some View {
        switch route {
        case .dashboard:
            HostDashboardView(service: services.challenges, hostId: hostId)
        case .myChallenges:
            MyChallengesView(service: services.challenges, tournaments: services.tournaments, hostId: hostId, scope: .all)
        case .drafts:
            MyChallengesView(service: services.challenges, tournaments: services.tournaments, hostId: hostId, scope: .drafts)
        case .selectQuiz:
            SelectQuizView(quizService: services.quizzes, categoryService: services.categories,
                           userId: hostId, mode: .newChallenge)
        case .settings(let challenge):
            ChallengeSettingsView(challenge: challenge, service: services.challenges)
        case .lobby(let challenge):
            ChallengeLobbyView(challenge: challenge, service: services.challenges, tournaments: services.tournaments)
        case .live(let challenge):
            HostLiveView(challenge: challenge, service: services.challenges, quizService: services.quizzes)
        case .results(let challenge):
            ChallengeResultsView(challenge: challenge)
        case .tournaments:
            MyTournamentsView(service: services.tournaments, hostId: hostId)
        case .createTournament:
            if let host = session.currentUser {
                CreateTournamentView(service: services.tournaments, challengeService: services.challenges, host: host)
            }
        case .tournament(let tournament):
            ManageTournamentView(tournament: tournament, service: services.tournaments)
        }
    }
}
