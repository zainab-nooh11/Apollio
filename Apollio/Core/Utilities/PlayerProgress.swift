//
//  PlayerProgress.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation

/// The rules for levels and streaks (Feature 10), in one place. XP per challenge is in
/// ScoreCalculator.xp. firestore.rules checks the same formulas: change both together.
/// `nonisolated`: also used inside Firestore transactions, off the main thread.
nonisolated struct PlayerProgress: Equatable, Sendable {
    static let xpPerLevel = 100

    var xp = 0
    var streak = 0
    var longestStreak = 0
    var lastPlayedDay = 0
    var challengesPlayed = 0
    var challengesWon = 0

    var level: Int { Self.level(forXP: xp) }

    /// The only level formula in the app: profiles, Rankings and badges all use it.
    static func level(forXP xp: Int) -> Int { xp / xpPerLevel + 1 }

    /// Adds one finished challenge.
    mutating func add(xpEarned: Int, rank: Int, score: Int, playedAt: Date) {
        let day = Self.day(of: playedAt)
        xp += xpEarned
        challengesPlayed += 1
        if rank == 1, score > 0 { challengesWon += 1 }
        // The same day keeps the streak, the next day adds 1, a gap restarts it.
        // A result claimed late, from before the last counted day, doesn't change it.
        if day > lastPlayedDay {
            streak = day == lastPlayedDay + 1 ? streak + 1 : 1
            lastPlayedDay = day
        }
        longestStreak = max(longestStreak, streak)
    }

    /// Days since 1970 in Bahrain time (UTC+3, no daylight saving), so a day starts at
    /// midnight in Bahrain on every device and in the security rules.
    static func day(of date: Date) -> Int {
        Int(((date.timeIntervalSince1970 + 3 * 3_600) / 86_400).rounded(.down))
    }
}

extension AppUser {
    /// The streak to show: 0 once a whole day was missed (the stored value changes on the next play).
    func currentStreak(on date: Date = .now) -> Int {
        guard let lastPlayedDay else { return streak }
        return PlayerProgress.day(of: date) - lastPlayedDay <= 1 ? streak : 0
    }

    /// When to remind the player: the next 7 PM on the phone's clock that falls on a day they
    /// haven't played yet and still have a streak to lose. nil when there isn't one.
    func streakReminderDate(after now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard let lastPlayedDay else { return nil }
        // Played today: tomorrow. The third day covers time zones far from Bahrain's.
        return (0...2).lazy
            .compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
            .compactMap { calendar.date(bySettingHour: 19, minute: 0, second: 0, of: $0) }
            .first { $0 > now && PlayerProgress.day(of: $0) > lastPlayedDay && self.currentStreak(on: $0) > 0 }
    }

    /// XP earned since the current level began, out of PlayerProgress.xpPerLevel.
    var xpInLevel: Int { xp % PlayerProgress.xpPerLevel }
    var xpToNextLevel: Int { PlayerProgress.xpPerLevel - xpInLevel }

    /// Copies the progress fields from a newer version of the same profile.
    mutating func takeProgress(from newer: AppUser) {
        xp = newer.xp
        streak = newer.streak
        longestStreak = newer.longestStreak
        lastPlayedDay = newer.lastPlayedDay
        challengesPlayed = newer.challengesPlayed
        stats = newer.stats
        bahrain = newer.bahrain ?? bahrain
    }
}
