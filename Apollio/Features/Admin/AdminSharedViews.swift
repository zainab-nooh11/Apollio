//
//  AdminSharedViews.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

// MARK: - Status colors (Figma: plain colored words, not pills)

extension UserDisplayStatus {
    var color: Color {
        switch self {
        case .active:    Color.brandGreen
        case .suspended: Color.appTextSecondary
        case .removed:   Color.appTextSecondary
        case .reported:  Color.appError
        }
    }
}

extension QuizDisplayStatus {
    var color: Color {
        switch self {
        case .draft:    Color.appTextSecondary
        case .active:   Color.brandGreen
        case .reported: Color.appError
        case .removed:  Color.appTextSecondary
        }
    }
}

struct AdminStatusText: View {
    let title: String
    let color: Color

    var body: some View {
        Text(L(title))
            .font(.appFootnote)
            .foregroundStyle(color)
    }
}

// MARK: - Layout pieces

/// Rounded square with an icon (the avatar / book tile in the lists).
struct AdminIconTile: View {
    let systemImage: String
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42))
            .foregroundStyle(Color.appPrimaryButton)
            .frame(width: size, height: size)
            .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: size >= 80 ? 28 : AppRadius.field))
            .accessibilityHidden(true)
    }
}

/// "ACCOUNT OVERVIEW", "QUESTIONS", "ANSWERS" section titles.
struct AdminSectionTitle: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(L(title).uppercased())
            .font(.appTitle)
            .foregroundStyle(Color.appTextPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// White card that holds rows with dividers between them (Figma: the user / quiz lists).
struct AdminListCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
            .appCardShadow()
    }
}

struct AdminRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.appBorder)
            .frame(height: 0.5)
            .padding(.horizontal, AppSpacing.medium)
    }
}

/// Small number card ("12 Questions"). Same look as the dashboard's cards.
struct AdminStatTile: View {
    let value: Int
    let title: String

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(value.formatted())
                    .font(.title.bold())
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(L(title))
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Buttons

/// Pale red capsule for dangerous actions (Remove Account, Delete Quiz, Delete Question).
struct AdminDangerButton: View {
    let title: String
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(L(title)).font(.appHeadline).opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(Color.appError) }
            }
            .foregroundStyle(Color.appError)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appErrorBackground))
            .overlay(Capsule().stroke(Color.appError.opacity(0.25), lineWidth: 1))
        }
        .disabled(isLoading)
    }
}

/// Looks like the team's PrimaryButton, but as a label, so it can sit inside a NavigationLink.
struct AdminPrimaryLabel: View {
    let title: String

    var body: some View {
        Text(L(title))
            .font(.appHeadline)
            .foregroundStyle(Color.appPrimaryButtonText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appPrimaryButton))
            .appButtonShadow()
    }
}

/// Looks like the team's SecondaryButton, but as a label, so it can sit inside a NavigationLink.
struct AdminSecondaryLabel: View {
    let title: String

    var body: some View {
        Text(L(title))
            .font(.appHeadline)
            .foregroundStyle(Color.brandBlueText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appSurface))
            .overlay(Capsule().stroke(Color.appBorder, lineWidth: 1))
    }
}
