//
//  PlayerNoticesViewModel.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class PlayerNoticesViewModel {
    private(set) var notices: [UserNotice] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    private let userID: String
    private let service: any UserNoticeService

    init(userID: String, service: any UserNoticeService) {
        self.userID = userID
        self.service = service
    }

    var unreadCount: Int {
        notices.filter { !$0.isRead }.count
    }

    func load() async {
        isLoading = notices.isEmpty
        defer { isLoading = false }

        do {
            notices = try await service.fetchNotices(userID: userID)
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    /// Called when the player taps a message.
    func markRead(_ notice: UserNotice) async {
        guard !notice.isRead else { return }
        try? await service.markNoticeRead(id: notice.id)
        await load()
    }
}
