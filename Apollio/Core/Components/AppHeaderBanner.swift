//
//  AppHeaderBanner.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

extension View {
    /// Olympian Blue banner behind a screen's header (Figma: "Gradient header"), with rounded
    /// bottom corners. It extends under the status bar and stays filled when the scroll view
    /// bounces. Put white text on it. Same look as the Admin dashboard and Create Quiz headers.
    func appHeaderBanner() -> some View {
        background {
            VStack(spacing: 0) {
                Color.brandBlue.frame(height: 400)
                UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36, style: .continuous)
                    .fill(LinearGradient(colors: [.brandBlue, Color.brandBlue.opacity(0.8)],
                                         startPoint: .top, endPoint: .bottom))
            }
            .padding(.top, -400)
            .accessibilityHidden(true)
        }
    }
}
