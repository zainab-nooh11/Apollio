//
//  RootView.swift
//  Apollio
//
//  Created by Zainab Nooh on 25/11/2026.
//

import SwiftUI

/// Decides which flow the app shows.
/// Stage 1: always the Welcome screen. Session-based routing (Splash → Auth → MainTabView) comes in Stage 5.
struct RootView: View {
    var body: some View {
        WelcomeView()
    }
}

#Preview {
    RootView()
        .environment(SessionManager.preview)
}
