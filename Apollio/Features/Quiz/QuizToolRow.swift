//
//  QuizToolRow.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct QuizToolRow: View {
    let systemImage: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 20))
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 48, height: 48)
                .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.field))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(L(title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L(subtitle))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }

            Spacer(minLength: AppSpacing.small)

            Image(systemName: "chevron.right")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    QuizToolRow(systemImage: "plus", title: "Create Custom Quiz", subtitle: "Write questions manually")
        .padding()
}
