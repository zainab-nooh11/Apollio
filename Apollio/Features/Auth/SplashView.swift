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

    private static let logoToTitleSpacing = AppSpacing.small

    var body: some View {
        ZStack {
            Color.launchBackground.ignoresSafeArea()

            // Centred on the whole screen at its natural size (80 pt), exactly like the
            // launch screen image, so it doesn't jump. Same size and corners as the Welcome logo.
            Image(.launchLogo)
                .accessibilityHidden(true)
                .overlay(alignment: .bottom) {
                    VStack(spacing: AppSpacing.small) {
                        Text(L("Apollio"))
                            .font(.appLargeTitle)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L("Learn. Play. Challenge."))
                            .font(.appSubheadline.weight(.medium))
                            .foregroundStyle(Color.brandBlueText)
                    }
                    .fixedSize()
                    // Places the text just below the logo (same gap as on Welcome)
                    // without moving the logo off-centre.
                    .alignmentGuide(.bottom) { _ in -Self.logoToTitleSpacing }
                    .opacity(showsTitle ? 1 : 0)
                }
        }
        // The launch screen centres its logo on the full screen, not the safe area.
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Apollio. Learn. Play. Challenge."))
        .onAppear {
            withAnimation(.easeOut(duration: 0.4).delay(0.15)) { showsTitle = true }
        }
    }
}

#Preview("Light") { SplashView().preferredColorScheme(.light) }
#Preview("Dark") { SplashView().preferredColorScheme(.dark) }
