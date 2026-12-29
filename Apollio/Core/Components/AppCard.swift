//
//  AppCard.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// Rounded surface container used for cards across the app.
struct AppCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(AppSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
            .appCardShadow()
    }
}

/// Small card showing a value and label (Streak, Level, Challenges won...).
/// Fills the height it's given: put `.fixedSize(horizontal: false, vertical: true)` on a row of
/// cards to make them all as tall as the tallest one.
struct StatCard: View {
    let value: String
    let label: String
    var systemImage: String? = nil

    var body: some View {
        AppCard {
            VStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage).foregroundStyle(Color.brandGold)
                }
                Text(value).font(.appTitle).foregroundStyle(Color.appTextPrimary)
                    // Long values such as "100 / 100" shrink instead of wrapping.
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(LocalizedStringKey(label)).font(.appFootnote).foregroundStyle(Color.appTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .combine)
    }
}
