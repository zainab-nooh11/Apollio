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
    /// Why it can't be chosen. The row turns grey (still readable) and loses its chevron.
    var disabledReason: String? = nil

    private func color(_ normal: Color) -> Color { disabledReason == nil ? normal : .appPlaceholder }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            HostIconTile(systemImage: systemImage, tint: color(.brandBlueText))
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title))
                    .font(.appHeadline)
                    .foregroundStyle(color(.appTextPrimary))
                Text(L(subtitle))
                    .font(.appFootnote)
                    .foregroundStyle(color(.appTextSecondary))
                if let disabledReason {
                    Text(L(disabledReason))
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(color(.appTextPrimary))
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            // chevron.forward points the right way in Arabic too.
            Image(systemName: disabledReason == nil ? "chevron.forward" : "nosign")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(color(.appTextSecondary))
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
        Text(L(title))
            .font(.appTitle)
            .foregroundStyle(Color.appTextPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One visibility choice (Figma: radio cards with an icon and a radio circle): Public / Private for
/// challenges, Public / Hidden for tournaments.
struct HostVisibilityOption: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.medium))
                    // One line, so the title never breaks in the middle of a word.
                    Text(L(title))
                        .font(.appHeadline)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
            }
            .foregroundStyle(isSelected ? Color.brandBlueText : Color.appTextSecondary)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .fill(isSelected ? Color.brandBlue.opacity(0.12) : Color.appFieldFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .strokeBorder(isSelected ? Color.brandBlueText : Color.appBorder.opacity(0.6),
                                  lineWidth: isSelected ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: AppRadius.field))
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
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
        createdAt.map { L("Created \($0.formatted(date: .abbreviated, time: .omitted))") }
    }
}
