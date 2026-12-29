//
//  QuizStatCard.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct QuizStatCard: View {
    let value: String
    let title: String
    var valueColor: Color = .appTextPrimary

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(value)
                    .font(.title.bold())
                    .foregroundStyle(valueColor)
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

#Preview {
    QuizStatCard(value: "12", title: L("My quizzes"))
        .padding()
}
