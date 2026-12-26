//
//  EditProfileViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation
import Observation

/// State and logic for EditProfileView: input, validation, saving and error messages.
@Observable
final class EditProfileViewModel {
    enum Field: Hashable {
        case fullName, username
    }

    // A field that is showing an error is re-checked as the user types (like Sign Up).
    var fullName: String {
        didSet {
            guard fullName != oldValue else { return }
            saveError = nil
            if fullNameError != nil { fullNameError = InputValidator.fullNameMessage(for: fullName) }
        }
    }
    /// Shown with "@" (Figma). It's removed when saving.
    var username: String {
        didSet {
            guard username != oldValue else { return }
            saveError = nil
            if usernameError != nil { usernameError = InputValidator.usernameMessage(for: username) }
        }
    }

    private(set) var fullNameError: String?
    private(set) var usernameError: String?
    /// Error from saving itself (e.g. no connection).
    private(set) var saveError: String?
    private(set) var isSaving = false
    /// The field to move the cursor to after a failed save.
    private(set) var invalidField: Field?

    private let original: AppUser
    private let session: SessionManager

    init(user: AppUser, session: SessionManager) {
        original = user
        self.session = session
        fullName = user.fullName
        username = "@\(user.username)"
    }

    private var hasChanges: Bool {
        InputValidator.trimmed(fullName) != original.fullName
            || InputValidator.normalizedUsername(username) != original.username
    }

    /// What happened when Save was tapped.
    enum SaveResult {
        case saved, unchanged, failed
    }

    /// Checks both fields, then saves.
    func save() async -> SaveResult {
        guard !isSaving else { return .failed }
        saveError = nil
        fullNameError = InputValidator.fullNameMessage(for: fullName)
        usernameError = InputValidator.usernameMessage(for: username)
        invalidField = fullNameError != nil ? .fullName : (usernameError != nil ? .username : nil)
        guard invalidField == nil else { return .failed }
        guard hasChanges else { return .unchanged }

        isSaving = true
        defer { isSaving = false }
        do {
            try await session.updateProfile(fullName: fullName, username: username)
            return .saved
        } catch AuthError.usernameTaken {
            // Shown on the field itself (Figma: EditProfile-UsernameTaken).
            usernameError = AuthError.usernameTaken.errorDescription
            invalidField = .username
        } catch is CancellationError {
            // The screen was closed while saving.
        } catch {
            saveError = (error as? LocalizedError)?.errorDescription ?? AuthError.unknown.errorDescription
        }
        return .failed
    }
}
