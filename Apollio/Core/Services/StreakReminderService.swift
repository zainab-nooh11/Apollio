//
//  StreakReminderService.swift
//  Apollio
//

import Foundation
import UserNotifications

/// Reminds a player at 7 PM to keep their streak (Settings → Streak reminders). Local
/// notifications only: no server and no Firebase.
/// RootView calls `update(for:)` whenever the player, their progress, the setting or the language
/// changes. A streak lasts until the end of the day after the last play, so there's never more
/// than one reminder to schedule: finishing a challenge moves it to the next day.
@MainActor
final class StreakReminderService {
    static let shared = StreakReminderService()

    /// One identifier, so there can't be two reminders.
    private static let notificationId = "streak-reminder"

    private let center = UNUserNotificationCenter.current()
    /// The permission question being asked, shared so it's never asked twice at once.
    private var permissionRequest: Task<Bool, Never>?
    /// Only the newest update may schedule, e.g. not one still waiting for permission at log out.
    private var latestUpdate = 0

    private init() {}

    /// Cancels the reminder, then schedules it again if this player still needs one.
    /// `nil` (signed out) only cancels.
    func update(for user: AppUser?) async {
        latestUpdate += 1
        let thisUpdate = latestUpdate
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationId])
        center.removeDeliveredNotifications(withIdentifiers: [Self.notificationId])

        guard UserDefaults.standard.bool(forKey: PlayerPreferenceKey.streakReminders),
              let user, user.role == .player,
              let date = user.streakReminderDate() else { return }
        guard await requestPermission(), thisUpdate == latestUpdate else { return }
        schedule(at: date)
    }

    private func schedule(at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = L("Keep your streak going!")
        content.body = L("Finish a challenge today so you don't lose your streak.")
        content.sound = .default
        // No time zone in the components: it stays 7 PM on the phone's clock.
        let time = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.notificationId, content: content, trigger: trigger))
    }

    /// True if notifications are allowed. iOS shows its question only the first time.
    func requestPermission() async -> Bool {
        if let permissionRequest { return await permissionRequest.value }
        let request = Task { [center] in
            (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        }
        permissionRequest = request
        defer { permissionRequest = nil }
        return await request.value
    }
}
