//
//  AdminDashboardViewModel.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminDashboardViewModel {
    let admin: AdminUser
    private(set) var stats: AdminStats?
    private(set) var loadFailed = false

    private let statsService: any AdminStatsService

    init(admin: AdminUser, statsService: any AdminStatsService) {
        self.admin = admin
        self.statsService = statsService
    }

    // MARK: Header text

    var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        let part = switch hour {
        case 5..<12:  "Morning"
        case 12..<17: "Afternoon"
        default:      "Evening"
        }
        return "Good \(part), \(admin.displayName)."
    }

    var dateText: String {
        Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    // MARK: Rows

    func subtitle(for route: AdminRoute) -> String {
        switch route {
        case .users:      "Search, warn, suspend"
        case .quizzes:    "Quiz library and questions"
        case .reports:    "\((stats ?? .placeholder).openReports) waiting"
        case .categories: "Add or rename"
        case .challenges: "Monitor public and private"
        case .settings:   "Preferences and account"
        case .changePassword: "Update your password"
        case .deleteAccount:  "Permanently delete your account"
        case .forgotPassword: "Reset your password"
        }
    }

    /// Only the Reports row shows a badge, and only when something is waiting.
    func badge(for route: AdminRoute) -> Int? {
        guard route == .reports, let count = stats?.openReports, count > 0 else { return nil }
        return count
    }

    // MARK: Loading

    /// - Parameter openReports: the real number of reports that are not resolved yet.
    ///   When it is given, it replaces the "Open reports" number from the stats service.
    func load(openReports: Int? = nil, users: Int? = nil, liveChallenges: Int? = nil) async {
        do {
            stats = try await statsService.fetchStats()
            if let openReports { stats?.openReports = openReports }
            // The same numbers as the Users and Challenges screens.
            if let users { stats?.users = users }
            if let liveChallenges { stats?.liveChallenges = liveChallenges }
            loadFailed = false
        } catch is CancellationError {
            // Pull-to-refresh / view disappeared – keep whatever we already had.
        } catch {
            loadFailed = true
            if stats == nil { stats = .zero }
        }
    }
}
