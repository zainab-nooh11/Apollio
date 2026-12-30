//
//  NewReportNotifier.swift
//  Apollio
//
//  Created by Zahra on 30/12/2026.
//
//  Tells the admin when a new report comes in. It checks the number of open reports every few
//  seconds while the admin is logged in, and shows a normal iOS notification when the number goes up.
//  It only does this when Settings → Notifications → "New reports" is ON.
//  (A real push notification needs a server, which the free plan doesn't have. This works while the
//  app is open or in the background for a short time, which is enough for the Simulator demo.)
//

import Foundation
import UserNotifications

@MainActor
final class NewReportNotifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NewReportNotifier()

    private var lastCount: Int?

    /// True unless the admin switched "New reports" off.
    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: AdminPreferenceKey.notifyNewReports) as? Bool ?? true
    }

    /// Asks iOS for permission to show notifications (iOS only asks the first time).
    func askForPermission() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Runs until the task is cancelled (when the admin logs out).
    func run(service: any AdminContentService) async {
        lastCount = nil
        if isEnabled { askForPermission() } else { UNUserNotificationCenter.current().delegate = self }

        while !Task.isCancelled {
            await check(service: service)
            try? await Task.sleep(for: .seconds(6))
        }
    }

    private func check(service: any AdminContentService) async {
        guard let count = try? await service.openReportCount() else { return }
        defer { lastCount = count }

        // The first check only remembers the number, so old reports don't ring when the admin logs in.
        guard let previous = lastCount, count > previous, isEnabled else { return }
        show(newReports: count - previous)
    }

    private func show(newReports: Int) {
        let content = UNMutableNotificationContent()
        if newReports == 1 {
            content.title = L("New report")
            content.body = L("Something was just reported. Open Reports to review it.")
        } else {
            content.title = L("New reports")
            content.body = String(format: L("%lld new reports are waiting for review."), newReports)
        }
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // Show the banner even while the app is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
