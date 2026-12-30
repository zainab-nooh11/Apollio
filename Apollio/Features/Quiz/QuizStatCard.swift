//
//  QuizStatCard.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Small number tile in the Create Quiz header. Same size and style as the
/// Host Dashboard tiles (Live / Waiting / Completed), so both screens match.
struct QuizStatCard: View {
    let value: String
    let title: String
    var valueColor: Color = .appTextPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .contentTransition(.numericText())
            Text(L(title))
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: AppRadius.field, style: .continuous).fill(Color.appSurface))
        .appCardShadow()
        .animation(.default, value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(value)")
    }
}

#Preview {
    QuizStatCard(value: "12", title: L("My quizzes"))
        .padding()
}
