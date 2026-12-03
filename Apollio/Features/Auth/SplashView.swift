//
//  SplashView.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import SwiftUI

/// Shown at launch while the saved session is restored.
/// Uses the same background colour and logo as the system launch screen
/// (Info.plist: LaunchBackground + LaunchLogo), so the hand-off is seamless;
/// the app name and tagline then fade in under the logo.
struct SplashView: View {
    @State private var showsTitle = false

    var body: some View {
        ZStack {
            Color.launchBackground.ignoresSafeArea()

            // Centred exactly like the launch screen image (192 pt), so it doesn't jump.
            Image(.launchLogo)
                .accessibilityHidden(true)
                .overlay(alignment: .bottom) {
                    VStack(spacing: AppSpacing.small) {
                        Text("Apollio")
                            .font(.appLargeTitle)
                            .foregroundStyle(Color.appTextPrimary)
                        Text("Learn. Play. Challenge.")
                            .font(.appSubheadline.weight(.medium))
                            .foregroundStyle(Color.brandBlueText)
                    }
                    .fixedSize()
                    .offset(y: 100)
                    .opacity(showsTitle ? 1 : 0)
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Apollio. Learn. Play. Challenge.")
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.15)) { showsTitle = true }
        }
    }
}

#Preview("Light") { SplashView().preferredColorScheme(.light) }
#Preview("Dark") { SplashView().preferredColorScheme(.dark) }
