//
//  TournamentChallengeFlow.swift
//  Apollio
//
//  Created by Zainab Nooh on 29/12/2026.
//

import SwiftUI

/// Creating a challenge without leaving Create Tournament. Passed to Challenge Settings.
struct TournamentChallengeSetup {
    /// Quizzes of the challenges already chosen: each challenge needs a different one.
    let usedQuizIDs: Set<String>
    /// Gets the saved challenge: public and waiting.
    let onCreated: (Challenge) -> Void
}

/// Shown in a sheet over Create Tournament, so the form underneath keeps everything entered.
/// Reuses Select a Quiz and Challenge Settings. Nothing is saved until "Add to Tournament".
struct TournamentChallengeFlow: View {
    let setup: TournamentChallengeSetup

    @State private var path: [Challenge] = []
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session

    var body: some View {
        NavigationStack(path: $path) {
            SelectQuizView(quizService: services.quizzes, categoryService: services.categories,
                           userId: session.currentUser?.id ?? "",
                           mode: .tournament { challenge in
                               // A quick second tap must not open the settings twice.
                               if path.isEmpty { path.append(challenge) }
                           },
                           usedQuizIDs: setup.usedQuizIDs)
                .navigationDestination(for: Challenge.self) { challenge in
                    ChallengeSettingsView(challenge: challenge, service: services.challenges, tournament: setup)
                }
        }
    }
}
