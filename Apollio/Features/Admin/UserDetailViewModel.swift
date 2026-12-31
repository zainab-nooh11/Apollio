//
//  UserDetailViewModel.swift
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

    // Suspend alert (the reason is optional)
    var isShowingSuspendAlert = false
    var suspendReason = ""

    // Remove alert (the reason is optional)
    var isShowingRemoveAlert = false
    var removeReason = ""

    // Feedback
    var infoMessage: String?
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
            warnError = L("You need to write something first")
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                isShowingWarnAlert = true
            }
            return
        }

        do {
            try await service.sendWarning(userID: userID, message: message)
            warnError = nil
            infoMessage = L("Your warning was sent to \(user?.name ?? "the user").")
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    // MARK: Suspend / unsuspend

    func beginSuspend() {
        suspendReason = ""
        isShowingSuspendAlert = true
    }

    /// The player gets a message, and can't play or create quizzes until an admin unsuspends them.
    func suspend() async {
        await setSuspended(true, reason: suspendReason)
    }

    func unsuspend() async {
        await setSuspended(false, reason: nil)
    }

    private func setSuspended(_ suspended: Bool, reason: String?) async {
        guard let user, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        let cleanReason = reason?.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await service.setUserSuspended(
                userID: userID,
                suspended: suspended,
                reason: (cleanReason?.isEmpty ?? true) ? nil : cleanReason
            )
            await load()
            infoMessage = suspended
                ? L("\(user.name) is now suspended. They got a message, and they can't play or create quizzes until you unsuspend them.")
                : L("\(user.name) can play and create quizzes again. They got a message about it.")
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    // MARK: Remove

    func beginRemove() {
        removeReason = ""
        isShowingRemoveAlert = true
    }

    /// The player gets an email, because the account is gone.
    func removeAccount() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        let cleanReason = removeReason.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await service.removeUser(userID: userID, reason: cleanReason.isEmpty ? nil : cleanReason)
            didRemove = true
        } catch {
            actionError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
