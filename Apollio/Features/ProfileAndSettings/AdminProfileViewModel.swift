//
//  AdminProfileViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminProfileViewModel {
    // Input
    var fullName = ""
    var username = ""
    var avatarData: Data?

    // State
    var fullNameError: String?
    var usernameError: String?
    /// The saved profile (the header and the top card show this, not what is being typed).
    private(set) var savedProfile: AdminProfile?
    private(set) var isSaving = false
    private(set) var loadFailed = false
    private(set) var saveError: String?
    /// True after saving: the view shows "Profile saved" and then goes back.
    var didSave = false

    private let service: any AdminSettingsService
    private var hasLoaded = false

    init(service: any AdminSettingsService) {
        self.service = service
    }

    func load() async {
        guard !hasLoaded else { return }
        do {
            let profile = try await service.fetchProfile()
            savedProfile = profile
            fullName = profile.fullName
            username = profile.username
            avatarData = profile.avatarData
            hasLoaded = true
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    @discardableResult
    func validate() -> Bool {
        let name = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        fullNameError = name.isEmpty ? L("Full name is required") : nil

        let user = Self.cleanUsername(username)
        let isValid = (3...20).contains(user.count) && user.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
        usernameError = isValid ? nil : L("Use 3 to 20 letters, numbers or underscores")

        return fullNameError == nil && usernameError == nil
    }

    func save() async {
        guard !isSaving, validate() else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            var profile = try await service.fetchProfile()
            profile.fullName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
            profile.username = Self.cleanUsername(username)
            profile.avatarData = avatarData
            try await service.saveProfile(profile)
            savedProfile = profile
            username = profile.username
            saveError = nil
            didSave = true
        } catch {
            saveError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    /// "  @aliM " → "aliM"
    private static func cleanUsername(_ text: String) -> String {
        var user = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if user.hasPrefix("@") { user.removeFirst() }
        return user
    }
}
