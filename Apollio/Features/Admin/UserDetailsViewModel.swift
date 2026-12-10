//
//  UserDetailsViewModel.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class UserDetailViewModel {
    private(set) var user: ManagedUser?
    private(set) var loadFailed = false
    private(set) var isWorking = false

    // Warn alert
    var isShowingWarnAlert = false
    var warningMessage = ""
    var warnError: String?

    // Feedback + confirmation
    var infoMessage: String?
    var isConfirmingRemove = false
    private(set) var actionError: String?
    /// Becomes true after the account was removed (the view then goes back to the list).
    private(set) var didRemove = false

    private let userID: String
    private let service: any AdminContentService

    init(userID: String, service: any AdminContentService) {
        self.userID = userID
        self.service = service
    }

    func load() async {
        do {
            user = try await service.fetchUser(id: userID)
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    // MARK: Warn

    func beginWarning() {
        warningMessage = ""
        warnError = nil
        isShowingWarnAlert = true
    }

    func cancelWarning() {
        warnError = nil
    }

    func sendWarning() async {
        let message = warningMessage.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !message.isEmpty else {
            // An alert closes by itself when a button is tapped, so open it again with the error.
            warnError = "You need to write something first"
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                isShowingWarnAlert = true
            }
            return
        }

        do {
            try await service.sendWarning(userID: userID, message: message)
            warnError = nil
            infoMessage = "Your warning was sent to \(user?.name ?? "the user")."
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
        }
    }

    // MARK: Suspend / unsuspend

    func toggleSuspension() async {
        guard let user, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        let shouldSuspend = user.status != .suspended
        do {
            try await service.setUserSuspended(userID: userID, suspended: shouldSuspend)
            await load()
            infoMessage = shouldSuspend
                ? "\(user.name) is now suspended."
                : "\(user.name) can use the app again."
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
        }
    }

    // MARK: Remove

    func removeAccount() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await service.removeUser(userID: userID)
            didRemove = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
        }
    }
}
