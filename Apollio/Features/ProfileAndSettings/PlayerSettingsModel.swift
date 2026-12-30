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
    static let streakReminders = "player.streakReminders"
}
