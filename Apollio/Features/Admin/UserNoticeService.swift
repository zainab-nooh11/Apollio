//
//  UserNoticeService.swift
//  Apollio
//
//  Created by Zahra on 22/12/2026.
//

import Foundation

protocol UserNoticeService: Sendable {
    /// The player's in-app messages, newest first.
    func fetchNotices(userID: String) async throws -> [UserNotice]
    func markNoticeRead(id: String) async throws
    /// Active players can play and create quizzes. Suspended or removed players can't.
    func fetchAccountStatus(userID: String) async throws -> AccountStatus
}
