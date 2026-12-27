//
//  ReportSubmissionService.swift
//  Apollio
//
//  Created by Zahra on 22/12/2026.
//
//  The only thing the PLAYER side needs from the reports: send one. The admin service
//  (AdminContentService) follows this too, so a report made by a player shows up in the admin's Reports.
//

import Foundation

protocol ReportSubmissionService: Sendable {
    /// Called after a player chose a reason (ReportReasonSheet). If the same thing was already reported
    /// for the same reason, the number of players goes up instead of making a second report.
    func submitReport(targetKind: ReportTargetKind, targetID: String, quizID: String?, title: String, reason: String) async throws
}
/// What the player screens use to send a report.
enum PlayerReporting {
    @MainActor static var service: any ReportSubmissionService { AdminServiceFactory.content() }
}
