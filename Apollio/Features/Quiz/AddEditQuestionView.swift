//
//  AddEditQuestionView.swift
//  Apollio
//
//  Created by Ejlal hashem
//

import SwiftUI

struct AddEditQuestionView: View {
    @Environment(\.dismiss) private var dismiss

    let draft: QuizDraft

    @State private var question = ""
    @State private var options = ["", "", ""]
    @State private var showErrors = false
    @State private var goToReview = false

    private let letters = ["A", "B", "C", "D", "E", "F"]

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: "QUIZ CREATOR",
                    title: "Write your question"
                )

                QuizStepProgress(step: 2)

                formCard
            }
        }
        .safeAreaInset(edge: .bottom) {
            actionButtons
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.small)
                .padding(.bottom, AppSpacing.small)
                .frame(maxWidth: AppLayout.maxFormWidth)
                .frame(maxWidth: .infinity)
        }
        .appScreenBackground()
        .appNavigationBar("Add Question")
        .navigationDestination(isPresented: $goToReview) {
            ReviewQuestionsView(draft: draft)
        }
    }

    // MARK: Form card

    private var formCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                AppTextField(
                    title: "Question",
                    placeholder: "Enter your question",
                    text: $question,
                    errorMessage: questionError,
                    autocapitalization: .sentences
                )

                ForEach(options.indices, id: \.self) { index in
                    AppTextField(
                        title: "Option \(letters[index])",
                        placeholder: "Enter option \(letters[index])",
                        text: $options[index],
                        errorMessage: optionError(at: index),
                        autocapitalization: .sentences
                    )
                }
            }
        }
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: "Add question") {
                addQuestion()
            }

            SecondaryButton(
                title: "Add another option",
                isEnabled: options.count < letters.count
            ) {
                options.append("")
            }
        }
    }

    // MARK: Validation

    private var filledOptionCount: Int {
        options.filter { !$0.isBlank }.count
    }

    private var questionError: String? {
        guard showErrors, question.isBlank else { return nil }
        return "Enter your question"
    }

    private func optionError(at index: Int) -> String? {
        guard showErrors, filledOptionCount < 2 else { return nil }
        let firstEmpty = options.firstIndex { $0.isBlank }
        return index == firstEmpty ? "Add at least two answer options" : nil
    }

    private func addQuestion() {
        showErrors = true
        guard !question.isBlank, filledOptionCount >= 2 else { return }

        let cleanOptions = options.filter { !$0.isBlank }.map { $0.trimmed }
        draft.add(DraftQuestion(text: question.trimmed, options: cleanOptions))

        // Clear the form so "Add another question" starts fresh, then show the review.
        question = ""
        options = ["", "", ""]
        showErrors = false
        goToReview = true
    }
}

private extension String {
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

#Preview {
    NavigationStack {
        AddEditQuestionView(draft: QuizDraft())
    }
}
