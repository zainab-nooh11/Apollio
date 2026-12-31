//
//  QuizQuestionsCard.swift
//  Apollio
//
//  Created by Ejlal hashem
//

import SwiftUI

/// White card listing the questions, one row each (Figma: Review questions).
/// Tapping a row opens it to edit or delete.
struct QuizQuestionsCard: View {
    let draft: QuizDraft

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(draft.questions.enumerated()), id: \.element.id) { index, question in
                if index > 0 {
                    Rectangle()
                        .fill(Color.appBorder)
                        .frame(height: 0.5)
                        .padding(.horizontal, AppSpacing.medium)
                }
                NavigationLink {
                    AddEditQuestionView(draft: draft, editingIndex: index)
                } label: {
                    QuizQuestionRow(number: index + 1, question: question)
                }
                .buttonStyle(.plain)
            }
        }
        .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
        .appCardShadow()
    }
}

private struct QuizQuestionRow: View {
    let number: Int
    let question: Question

    private var numberText: String {
        number < 10 ? "0\(number)" : "\(number)"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 40, height: 40)
                .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.field))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(numberText) · \(question.text)")
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                Text(L("Correct answer · \(question.correctAnswer ?? "Not chosen")"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: AppSpacing.small)

            Image(systemName: "chevron.right")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        QuizQuestionsCard(draft: QuizDraft.sample)
            .padding()
    }
}
