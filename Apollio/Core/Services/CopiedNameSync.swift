//
//  CopiedNameSync.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation

/// Quizzes store their creator's name, and challenges and tournaments their host's, for display. After a rename,
/// this updates those copies.
enum CopiedNameSync {
    /// Runs when the name changes and at launch. The last name saved is remembered on the device, so
    /// it normally does nothing, and an interrupted update is finished next time.
    static func run(for user: AppUser, quizzes: any QuizService, challenges: any ChallengeService,
                    tournaments: any TournamentHostService, defaults: UserDefaults = .standard) async {
        let key = "profile.copiedName.\(user.id)"
        guard !user.fullName.isEmpty, defaults.string(forKey: key) != user.fullName else { return }
        do {
            try await quizzes.updateOwnerName(user.fullName, ownedBy: user.id)
            try await challenges.updateHostName(user.fullName, hostedBy: user.id)
            try await tournaments.updateHostName(user.fullName, hostedBy: user.id)
            defaults.set(user.fullName, forKey: key)
        } catch {
            // Tried again at the next launch or rename.
        }
    }
}
