//
//  HostLobbyPlaceholderView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// TEMPORARY: where "Continue to Lobby" lands until the Challenge Lobby (Feature 3) is built.
/// Confirms the lobby opened and its join code was reserved. Replace with the real lobby.
struct HostLobbyPlaceholderView: View {
    let challenge: Challenge

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            HostIconTile(systemImage: "person.2", size: 64)
            Text(challenge.name)
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .multilineTextAlignment(.center)
            StatusBadge(style: challenge.status.badgeStyle)
            if !challenge.displayCode.isEmpty {
                Text("Join code \(challenge.displayCode)")
                    .font(.appHeadline.monospacedDigit())
                    .foregroundStyle(Color.brandBlueText)
            }
            Text("The lobby is open. Player list and Start Challenge arrive with the Challenge Lobby.")
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appScreenBackground()
        .appNavigationBar("Lobby")
    }
}
