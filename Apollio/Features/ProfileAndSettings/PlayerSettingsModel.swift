//
//  PlayerSettingsModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

/// Keys for the player's small switches and choices, kept on the device with @AppStorage.
/// (Language, Theme and Text size are shared with the admin side: see AppAppearance.swift.)
enum PlayerPreferenceKey {
    static let soundEffects = "player.soundEffects"
    static let backgroundMusic = "player.backgroundMusic"
    static let streakReminders = "player.streakReminders"
    static let challengeInvites = "player.challengeInvites"
    static let whoCanInvite = "player.whoCanInvite"
}

/// Settings → Privacy & appearance → Who can invite me
enum PlayerInvitePolicy: String, SettingsChoice {
    case everyone, friends, nobody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyone: "Everyone"
        case .friends:  "Friends only"
        case .nobody:   "Nobody"
        }
    }
}
