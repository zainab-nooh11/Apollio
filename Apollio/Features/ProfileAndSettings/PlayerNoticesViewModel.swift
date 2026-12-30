//
//  PlayerNoticesViewModel.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//
//  The warnings an admin sent to the player. Used by the "Warning Messages from Admin" button on the
//  profile (for the number in the bubble) and by the messages screen.
//

import Foundation
import Observation

@Observable
@MainActor
final class PlayerNoticesViewModel {
    /// Only the warnings, newest first. Old ones stay here after they were read.
    private(set) var notices: [UserNotice] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    /// The messages that were new when the screen opened. They keep their "new" look while the player
    /// is reading them, and turn gray when the screen closes.
    private var shownAsNew: Set<String> = []
    private var isMarking = false

    private let userID: String
    private let service: any UserNoticeService

    init(userID: String, service: any UserNoticeService) {
        self.userID = userID
        self.service = service
    }

    /// The number in the bubble: warnings the player has not seen yet.
    var unreadCount: Int {
        notices.filter { !$0.isRead }.count
    }

    func isNew(_ notice: UserNotice) -> Bool {
        !notice.isRead || shownAsNew.contains(notice.id)
    }

    func load() async {
        guard !isMarking else { return }
        isLoading = notices.isEmpty

        do {
            let all = try await service.fetchNotices(userID: userID)
            notices = all.filter { $0.kind == .warning }
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
        isLoading = false
    }

    /// The messages screen opened: remember which messages are new.
    func beginViewing() {
        shownAsNew = Set(notices.filter { !$0.isRead }.map(\.id))
    }

    /// The messages screen closed: everything counts as seen, so the bubble number goes down.
    func markAllSeen() async {
        let unread = notices.filter { !$0.isRead }
        shownAsNew = []
        guard !unread.isEmpty else { return }

        isMarking = true
        // Change the screen first, so the bubble updates at once.
        let ids = Set(unread.map(\.id))
        for index in notices.indices where ids.contains(notices[index].id) {
            notices[index].isRead = true
        }
        for notice in unread {
            try? await service.markNoticeRead(id: notice.id)
        }
        isMarking = false
    }
}
