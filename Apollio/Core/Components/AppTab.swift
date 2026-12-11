//
//  AppTab.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// The four bottom tabs from the Figma tab bar: Home, Play, Create Quiz, Profile.
enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home, play, createQuiz, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "Home"
        case .play: "Play"
        case .createQuiz: "Create Quiz"
        case .profile: "Profile"
        }
    }

    /// Outline symbols as in Figma. The native tab bar fills the selected one automatically.
    var systemImage: String {
        switch self {
        case .home: "house"
        case .play: "gamecontroller"
        case .createQuiz: "plus.circle"
        case .profile: "person"
        }
    }
}

/// Switches the main tab, e.g. Select a Quiz → "Create a Quiz" opens the Create Quiz tab.
/// Call it like a function: `selectTab(.createQuiz)` (same pattern as SwiftUI's DismissAction).
struct SelectTabAction {
    private let action: (AppTab) -> Void

    init(_ action: @escaping (AppTab) -> Void) {
        self.action = action
    }

    func callAsFunction(_ tab: AppTab) {
        action(tab)
    }
}

extension EnvironmentValues {
    /// Set by MainTabView; does nothing elsewhere (previews, admin flow).
    @Entry var selectTab = SelectTabAction { _ in }
}
