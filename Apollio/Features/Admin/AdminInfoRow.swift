//
//  AdminInfoRow.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

/// One row inside an AdminListCard: a title on the left and a value (or a chevron) on the right.
/// Used on the Challenge details screen and the Category usage card.
struct AdminInfoRow: View {
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var valueColor: Color = .appTextSecondary
    var showsChevron = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                if let subtitle {
                    Text(L(subtitle))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextPrimary)
                }
            }

            Spacer(minLength: AppSpacing.small)

            if let value {
                Text(value)
                    .font(.appBody)
                    .foregroundStyle(valueColor)
            }

            if showsChevron {
                Image(systemName: "chevron.forward")
                    .font(.appFootnote.weight(.semibold))
                    .foregroundStyle(Color.appTextSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.medium)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A row with a title, a small line under it, and a switch (Settings).
struct AdminToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L(title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L(subtitle))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
        }
        .tint(Color.brandGreen)
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 12)
    }
}

/// Pale red capsule for Log out / Delete account. A label, so it can sit inside a Button or a NavigationLink.
struct AdminDangerLabel: View {
    let title: String

    var body: some View {
        Text(L(title))
            .font(.appHeadline)
            .foregroundStyle(Color.appError)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appErrorBackground))
            .overlay(Capsule().stroke(Color.appError.opacity(0.25), lineWidth: 1))
    }
}
