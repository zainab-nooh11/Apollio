//
//  ChallengeAlertService.swift
//  Apollio
//
//  Created by Zainab Nooh on 19/12/2026.
//

import AudioToolbox
import UIKit
import UserNotifications

/// Tells a player in the waiting room that the host started the challenge (Features 3 and 12).
/// The waiting room calls it; it needs no Firebase and no server:
///     beginWaiting(for:)    when the waiting room opens
///     requestPermission()   when the player taps "I'm ready" (iOS asks only once)
///     challengeStarted()    when the challenge goes live
///     endWaiting()          when the waiting room closes
@MainActor
protocol ChallengeAlertService: AnyObject {
    func requestPermission() async
    func beginWaiting(for challengeName: String)
    func challengeStarted()
    func endWaiting()
}

/// Local alerts only (free; no push server, Apple push key or paid Apple account):
/// - App open: a short sound (Settings → Sound effects) and a haptic.
/// - App in the background: iOS keeps the app running for about 30 seconds, so the waiting room
///   still hears the start and this posts "Challenge started". A reminder is also scheduled in case
///   the app is suspended before the start. Not guaranteed after that: only remote push could
///   wake the app, and sending it needs Cloud Functions (paid Blaze plan).
@MainActor
final class LocalChallengeAlertService: ChallengeAlertService {
    static let shared = LocalChallengeAlertService()

    /// How long after leaving the app the reminder appears (iOS gives about 30 seconds of running time).
    static let reminderDelay: TimeInterval = 20
    /// One identifier, so "started" replaces the reminder instead of showing both.
    private static let notificationId = "challenge-start"
    /// Sound for the in-app alert ("Tri-tone").
    private static let startSound: SystemSoundID = 1007

    private let center = UNUserNotificationCenter.current()
    private var waitingName: String?
    private var isInBackground = false
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    private init() {
        let notifications = NotificationCenter.default
        notifications.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.didEnterBackground() }
        }
        notifications.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.willEnterForeground() }
        }
    }

    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    func beginWaiting(for challengeName: String) {
        waitingName = challengeName
    }

    func challengeStarted() {
        guard let name = waitingName else { return }
        waitingName = nil
        if isInBackground {
            post(title: L("Challenge started!"),
                 body: L("\(name) has begun. Open Apollio to answer the first question."))
        } else {
            if UserDefaults.standard.object(forKey: PlayerPreferenceKey.soundEffects) as? Bool ?? true {
                AudioServicesPlaySystemSound(Self.startSound)
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    func endWaiting() {
        waitingName = nil
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationId])
        endBackgroundTask()
    }

    // MARK: App in the background

    private func didEnterBackground() {
        isInBackground = true
        guard let name = waitingName else { return }
        // Keeps the waiting room's listener running for the time iOS allows.
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: L("Waiting for challenge start")) { [weak self] in
            self?.endBackgroundTask()
        }
        schedule(title: L("Still in \(name)?"),
                 body: L("The host can start any moment. Come back to Apollio so you don't miss it."),
                 after: Self.reminderDelay)
    }

    private func willEnterForeground() {
        isInBackground = false
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationId])
        center.removeDeliveredNotifications(withIdentifiers: [Self.notificationId])
        endBackgroundTask()
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    // MARK: Notifications

    private func post(title: String, body: String) {
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationId])
        add(title: title, body: body, trigger: nil) { [weak self] in
            // Done once the notification is handed to iOS.
            self?.endBackgroundTask()
        }
    }

    private func schedule(title: String, body: String, after seconds: TimeInterval) {
        add(title: title, body: body, trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false))
    }

    private func add(title: String, body: String, trigger: UNNotificationTrigger?,
                     completion: (@MainActor () -> Void)? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: Self.notificationId, content: content, trigger: trigger)
        center.add(request) { _ in
            Task { @MainActor in completion?() }
        }
    }
}
