//
//  QuizStepProgress.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct QuizStepProgress: View {
    let step: Int
    var total: Int = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.brandBlue.opacity(0.2))
                    Capsule()
                        .fill(Color.brandBlue)
                        .frame(width: proxy.size.width * CGFloat(step) / CGFloat(total))
                }
            }
            .frame(height: 4)

            Text(L("STEP \(step) OF \(total)"))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.brandBlueText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step) of \(total)")
    }
}

#Preview {
    QuizStepProgress(step: 1)
        .padding()
}
