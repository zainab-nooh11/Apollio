//
//  AdminSettingsModels.swift
//  Apollio
//
//  Created by Zahra on 15/12/2026.
//

import SwiftUI

/// The admin's own profile (Settings → Profile).
struct AdminProfile: Equatable, Sendable {
    var fullName: String
    var username: String
    var email: String
    var avatarData: Data?
}

/// Keys for the admin's small switches, kept on the device with @AppStorage.
/// (Language, Theme and Text size are shared with the player side: see AppAppearance.swift.)
nonisolated enum AdminPreferenceKey {
    static let notifyNewReports = "admin.notifyNewReports"
    /// Settings → Moderation → "Let the word filter report offensive words"
    static let wordFilterReports = "admin.wordFilterReports"
}

// MARK: - Navigation values for the settings screens

struct AdminProfileRoute: Hashable {}
struct BadWordsRoute: Hashable {}
struct ReportProblemRoute: Hashable {}
