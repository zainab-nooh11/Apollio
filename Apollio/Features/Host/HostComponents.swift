//
//  HostComponents.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// Rounded icon square used by host rows and cards (Figma: icon tiles).
struct HostIconTile: View {
    let systemImage: String
    var tint: Color = .brandBlueText
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.28).fill(Color.appFieldFill))
            .accessibilityHidden(true)
    }
}

/// Tappable row with an icon tile, title, subtitle and chevron (Host Dashboard, Select a Quiz).
struct HostActionRow: View {
    let systemImage: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            HostIconTile(systemImage: systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(subtitle)
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, AppSpacing.small + 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Title row for a section inside a scrolling screen.
struct HostSectionTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.appTitle)
            .foregroundStyle(Color.appTextPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

extension Challenge.Status {
    var badgeStyle: StatusBadge.Style {
        switch self {
        case .draft:     .draft
        case .waiting:   .waiting
        case .live:      .live
        case .completed: .completed
        case .removed:   .removed
        }
    }
}

extension Challenge {
    /// "12 questions · Public"
    var summaryText: String { "\(questionCountText) · \(visibility.title)" }

    /// "Created Nov 12, 2026"
    var createdText: String? {
        createdAt.map { "Created \($0.formatted(date: .abbreviated, time: .omitted))" }
    }
}
