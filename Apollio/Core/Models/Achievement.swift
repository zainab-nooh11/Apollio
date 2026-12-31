//
//  Achievement.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation

/// Achievement badges (Feature 10): three tracks, each with an easy badge and a harder one, for
/// learning, playing daily and winning. Laurels were the winner's prize in Apollo's games.
/// Worked out from the player's saved totals, so nothing extra is stored, and a badge is never lost
/// (streak badges use the longest streak).
enum Achievement: String, CaseIterable, Identifiable {
    // The easier row first, so each pair lines up in a three-column grid.
    case firstSteps, onARoll, firstLaurel
    case risingScholar, weekWarrior, laurelChampion

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstSteps:     "First Steps"
        case .onARoll:        "On a Roll"
        case .firstLaurel:    "First Laurel"
        case .risingScholar:  "Rising Scholar"
        case .weekWarrior:    "Week Warrior"
        case .laurelChampion: "Laurel Champion"
        }
    }

    /// How to earn it.
    var requirement: String {
        switch self {
        case .firstSteps:     L("Finish a challenge")
        case .onARoll:        L("Play 3 days in a row")
        case .firstLaurel:    L("Win a challenge")
        case .risingScholar:  L("Reach level \(goal)")
        case .weekWarrior:    L("Play 7 days in a row")
        case .laurelChampion: L("Win \(goal) challenges")
        }
    }

    var systemImage: String {
        switch self {
        case .firstSteps:     "shoeprints.fill"
        case .onARoll:        "flame.fill"
        case .firstLaurel:    "trophy.fill"
        case .risingScholar:  "building.columns.fill"
        case .weekWarrior:    "shield.lefthalf.filled"
        case .laurelChampion: "crown.fill"
        }
    }

    var goal: Int {
        switch self {
        case .firstSteps, .firstLaurel: 1
        case .onARoll: 3
        case .weekWarrior: 7
        case .risingScholar, .laurelChampion: 5
        }
    }

    func isEarned(by user: AppUser) -> Bool {
        switch self {
        case .firstSteps:                    (user.challengesPlayed ?? 0) >= goal
        case .onARoll, .weekWarrior:         (user.longestStreak ?? 0) >= goal
        case .firstLaurel, .laurelChampion:  user.stats.challengesWon >= goal
        case .risingScholar:                 user.level >= goal
        }
    }

    /// Steps done so far, at most `goal`. Streak badges follow the current streak until they're earned.
    func stepsDone(by user: AppUser) -> Int {
        if isEarned(by: user) { return goal }
        let steps = switch self {
        case .firstSteps: user.challengesPlayed ?? 0
        case .onARoll, .weekWarrior: user.currentStreak()
        case .firstLaurel, .laurelChampion: user.stats.challengesWon
        case .risingScholar: user.level
        }
        return min(steps, goal)
    }

    static func earned(by user: AppUser) -> [Achievement] {
        allCases.filter { $0.isEarned(by: user) }
    }
}
