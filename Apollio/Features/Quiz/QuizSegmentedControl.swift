//
//  QuizSegmentedControl.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Pill-shaped picker (Figma: Difficulty, Time per question, Visibility).
/// Works with any type: `label` turns each option into the text shown.
struct QuizSegmentedControl<Value: Hashable>: View {
    let title: String
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(title))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)

            HStack(spacing: 0) {
                ForEach(options, id: \.self) { option in
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = option
                        }
                    } label: {
                        Text(L(label(option)))
                            .font(.appFootnote.weight(.medium))
                            .foregroundStyle(Color.appTextPrimary)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background {
                                if selection == option {
                                    Capsule().fill(Color.appSurface)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == option ? .isSelected : [])
                }
            }
            .padding(4)
            .background(Capsule().fill(Color.appFieldFill))
        }
    }
}

#Preview {
    @Previewable @State var difficulty = Quiz.Difficulty.easy
    QuizSegmentedControl(
        title: L("Difficulty"),
        options: Quiz.Difficulty.allCases,
        selection: $difficulty
    ) { $0.title }
    .padding()
}
