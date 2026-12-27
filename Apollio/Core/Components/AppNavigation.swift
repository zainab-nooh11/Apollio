//
//  AppNavigation.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

extension View {
    /// Native inline title with the glass back button (Figma: Toolbar - Top).
    func appNavigationBar(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Large title shown under the toolbar, with an optional subtitle line underneath
/// (Figma: Login, Sign Up, Forgot Password).
///
/// `eyebrow` is a small label above the title. It is hidden by default so screens stay
/// consistent; pass one only where it adds meaning (e.g. "ADMIN" on admin screens).
struct ScreenHeader: View {
    var eyebrow: String? = nil
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let eyebrow {
                Text(eyebrow)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.brandBlueText)
            }
            Text(LocalizedStringKey(title))
                .font(.appLargeTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(LocalizedStringKey(subtitle))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Icon button for toolbars. Gets the glass style automatically.
/// .toolbar { ToolbarItem(placement: .topBarTrailing) {
///     ToolbarIconButton(systemImage: "gearshape", label: "Settings") { ... } } }
struct ToolbarIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { Image(systemName: systemImage) }
            // Same colour as the back button, not the blue app tint (Figma: Toolbar - Top).
            .tint(Color.primary)
            .accessibilityLabel(label)
    }
}

/// Placeholder for screens a teammate hasn't built yet.
struct ComingSoonView: View {
    let title: String

    var body: some View {
        EmptyStateView(systemImage: "hammer", title: title,
                       message: "This screen is coming soon.")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appScreenBackground()
            .appNavigationBar(title)
    }
}
