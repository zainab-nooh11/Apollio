//
//  AdminModels.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import Foundation

struct AdminUser: Equatable, Sendable {
    let id: String
    let displayName: String
    let email: String
}

struct AdminStats: Equatable, Sendable {
    var users: Int
    var openReports: Int
    var liveChallenges: Int

    static let zero = AdminStats(users: 0, openReports: 0, liveChallenges: 0)
    /// Used (redacted) while the real numbers are loading.
    static let placeholder = AdminStats(users: 1_000, openReports: 10, liveChallenges: 10)
}

/// Every screen the admin can navigate to from the dashboard.
enum AdminRoute: Hashable {
    case users, quizzes, reports, categories, challenges, settings
    case changePassword, changeEmail, deleteAccount, forgotPassword

    /// The rows shown in the "Manage Apollio" card, in order.
    static let manageable: [AdminRoute] = [.users, .quizzes, .reports, .categories, .challenges]

    var title: String {
        switch self {
        case .users:      "Users"
        case .quizzes:    "Quizzes"
        case .reports:    "Reports"
        case .categories: "Categories"
        case .challenges: "Challenges"
        case .settings:   "Settings"
        case .changePassword: "Change password"
        case .changeEmail:    "Change email"
        case .deleteAccount:  "Delete account"
        case .forgotPassword: "Forgot password"
        }
    }

    var systemImage: String {
        switch self {
        case .users:      "person"
        case .quizzes:    "book"
        case .reports:    "flag"
        case .categories: "tray.full"
        case .challenges: "trophy"
        case .settings:   "gearshape"
        case .changePassword: "key"
        case .changeEmail:    "envelope"
        case .deleteAccount:  "trash"
        case .forgotPassword: "questionmark.circle"
        }
    }
}

enum AdminAuthError: LocalizedError {
    case invalidCredentials
    case notAnAdministrator
    case wrongPassword
    case network

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: L("The email or password is incorrect.")
        case .notAnAdministrator: L("This account doesn't have administrator access.")
        case .wrongPassword:      L("That password is incorrect.")
        case .network:            L("Check your internet connection and try again.")
        }
    }
}
