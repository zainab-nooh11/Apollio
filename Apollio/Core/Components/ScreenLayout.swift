//
//  ScreenLayout.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

extension View {
    /// App gradient background (Figma: top, 55% mid stop, bottom) with the two soft
    /// "atmosphere" circles from the Figma frames. Apply to the root of every screen.
    func appScreenBackground() -> some View {
        background(AppScreenBackground())
    }

    /// Centres content and limits its width so screens look right on iPad.
    func readableContentWidth() -> some View {
        frame(maxWidth: AppLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
    }

    /// Soft card shadow from Figma. Stronger black in dark mode so it stays visible.
    func appCardShadow() -> some View { modifier(AppShadowModifier(radius: 16, y: 4, opacity: 0.12)) }

    /// Shadow under primary buttons.
    func appButtonShadow() -> some View { modifier(AppShadowModifier(radius: 12, y: 4, opacity: 0.28)) }
}

/// Gradient plus blurred circles (Figma: Atmosphere / Blue top-right, Atmosphere / Sky bottom-left).
private struct AppScreenBackground: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: .appBackgroundTop, location: 0),
                        .init(color: .appBackgroundMid, location: 0.55),
                        .init(color: .appBackgroundBottom, location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )

                Circle()
                    .fill(Color.brandBlue.opacity(0.5))
                    .frame(width: 260, height: 260)
                    .blur(radius: 20)
                    .opacity(0.35)
                    .position(x: proxy.size.width, y: 30)

                Circle()
                    .fill(Color.appBackgroundTop.opacity(0.9))
                    .frame(width: 340, height: 340)
                    .blur(radius: 20)
                    .opacity(0.35)
                    .position(x: 40, y: proxy.size.height * 0.79)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct AppShadowModifier: ViewModifier {
    let radius: CGFloat
    let y: CGFloat
    let opacity: Double
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.shadow(
            color: scheme == .light
                ? Color(red: 0.12, green: 0.24, blue: 0.32).opacity(opacity)
                : Color.black.opacity(0.35),
            radius: radius, x: 0, y: y
        )
    }
}
