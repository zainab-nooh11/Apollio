//
//  AdminSettingsService.swift
//  Apollio
//
//  Created by Zahra on 15/12/2026.
//
//  The admin profile, the bad words list and "Report a problem". The view models only talk to
//  this protocol, so the demo data can be swapped for Firebase / Cloudinary later.
//

import Foundation

/// Sends a "Report a problem" message to customer service. Used by the admin AND the player settings.
protocol ProblemReportService: Sendable {
    /// Sends the message from this email address, with the pictures the person attached (JPEG data, can be empty).
    func sendProblemReport(from email: String, message: String, attachments: [Data]) async throws
}

protocol AdminSettingsService: ProblemReportService {
    func fetchProfile() async throws -> AdminProfile
    func saveProfile(_ profile: AdminProfile) async throws

    func fetchBadWords() async throws -> [String]
    func saveBadWords(_ words: [String]) async throws
}

/// Remembers every change while the app is running.
actor MockAdminSettingsService: AdminSettingsService {
    private var profile = AdminProfile(fullName: "Admin", username: "admin", email: "admin@apollio.com", avatarData: nil)
    private var badWords = ["spam", "scam", "idiot", "stupid", "loser", "dumb"]
    private var sentReports: [String] = []

    func fetchProfile() async throws -> AdminProfile {
        try await pause()
        return profile
    }

    func saveProfile(_ profile: AdminProfile) async throws {
        try await pause()
        self.profile = profile
    }

    func fetchBadWords() async throws -> [String] {
        try await pause()
        return badWords
    }

    func saveBadWords(_ words: [String]) async throws {
        try await pause()
        badWords = words
    }

    func sendProblemReport(from email: String, message: String, attachments: [Data]) async throws {
        try await pause()
        sentReports.append("\(email): \(message) (\(attachments.count) pictures)")
    }

    private func pause() async throws {
        try await Task.sleep(for: .milliseconds(300))
    }
}
