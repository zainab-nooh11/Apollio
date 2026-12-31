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
    /// nil adds a new question. A number edits that question (tapped on the review list).
    let editingIndex: Int?

    @State private var question = ""
    @State private var options = ["", "", ""]
    /// Which option is the correct answer. nil until the user taps a circle.
    @State private var correctIndex: Int? = nil
    @State private var showErrors = false
    @State private var goToReview = false

    @State private var showsDeleteConfirm = false

    /// A shared Question has 2 to 4 options, so the letters stop at D.
    private let letters = ["A", "B", "C", "D"]

    init(draft: QuizDraft, editingIndex: Int? = nil) {
        self.draft = draft
        self.editingIndex = editingIndex

        // Editing: start with the question's current text, options and answer.
        if let editingIndex, draft.questions.indices.contains(editingIndex) {
            let existing = draft.questions[editingIndex]
            _question = State(initialValue: existing.text)
            _options = State(initialValue: existing.options)
            _correctIndex = State(initialValue: existing.isAnswerHidden ? nil : existing.correctIndex)
        }
    }

    private var isEditing: Bool { editingIndex != nil }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: isEditing ? L("Edit question") : L("Write your question")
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
        .appNavigationBar(isEditing ? "Edit Question" : "Add Question")
        .navigationDestination(isPresented: $goToReview) {
            ReviewQuestionsView(draft: draft)
        }
        .alert(L("Delete question?"), isPresented: $showsDeleteConfirm) {
            Button(L("Cancel"), role: .cancel) { }
            Button(L("Delete"), role: .destructive) {
                if let editingIndex {
                    draft.removeQuestion(at: editingIndex)
                }
                dismiss()
            }
        } message: {
            Text(L("This question will be removed from the quiz."))
        }
    }

    // MARK: Form card

    private var formCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                AppTextField(
                    title: L("Question"),
                    placeholder: L("Enter your question"),
                    text: $question,
                    errorMessage: questionError,
                    autocapitalization: .sentences
                )

                Text(L("Tap a circle to mark the correct answer"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)

                ForEach(options.indices, id: \.self) { index in
                    HStack(alignment: .top, spacing: 10) {
                        AppTextField(
                            title: L("Option \(letters[index])"),
                            placeholder: L("Enter option \(letters[index])"),
                            text: $options[index],
                            errorMessage: optionError(at: index),
                            autocapitalization: .sentences
                        )

                        correctButton(for: index)
                            // Moves the circle down so it lines up with the text box, not the title.
                            .padding(.top, 36)
                    }
                }

                if let correctError {
                    Text(L(correctError))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appError)
                }
            }
        }
    }

    /// Circle next to an option: empty, or a green tick when it's the correct answer.
    private func correctButton(for index: Int) -> some View {
        let isCorrect = correctIndex == index

        return Button {
            correctIndex = index
        } label: {
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 26))
                .foregroundStyle(isCorrect ? Color.brandGreen : Color.appTextSecondary)
                .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Option \(letters[index]) is the correct answer")
        .accessibilityAddTraits(isCorrect ? .isSelected : [])
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: isEditing ? L("Save changes") : L("Add question")) {
                saveQuestion()
            }

            SecondaryButton(
                title: L("Add another option"),
                isEnabled: options.count < Question.maximumOptions
            ) {
                options.append("")
            }

            if isEditing {
                Button(L("Delete question"), role: .destructive) {
                    showsDeleteConfirm = true
                }
                .font(.appSubheadline.weight(.semibold))
                .foregroundStyle(Color.appError)
                .frame(minHeight: 36)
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
        guard showErrors, filledOptionCount < Question.minimumOptions else { return nil }
        let firstEmpty = options.firstIndex { $0.isBlank }
        return index == firstEmpty ? "Add at least two answer options" : nil
    }

    /// The correct answer must be chosen, and it can't be an empty option.
    private var correctError: String? {
        guard showErrors else { return nil }
        guard let correctIndex else { return "Choose the correct answer" }
        if options[correctIndex].isBlank { return "The correct answer can't be empty" }
        return nil
    }

    private func saveQuestion() {
        showErrors = true
        guard !question.isBlank,
              filledOptionCount >= Question.minimumOptions,
              let correctIndex,
              !options[correctIndex].isBlank
        else { return }

        // Keep only the filled options. The correct answer moves to its new position:
        // count the filled options before it. E.g. if option A is empty, C becomes the 2nd.
        let cleanOptions = options.filter { !$0.isBlank }.map { $0.trimmed }
        let newCorrectIndex = options[..<correctIndex].filter { !$0.isBlank }.count

        // Editing: replace the question (same id and type), then go back to the review list.
        if let editingIndex, draft.questions.indices.contains(editingIndex) {
            let old = draft.questions[editingIndex]
            draft.replaceQuestion(at: editingIndex, with: Question(
                id: old.id,
                type: old.type,
                text: question.trimmed,
                options: cleanOptions,
                correctIndex: newCorrectIndex
            ))
            dismiss()
            return
        }

        draft.add(Question(
            text: question.trimmed,
            options: cleanOptions,
            correctIndex: newCorrectIndex
        ))

        // Clear the form so "Add another question" starts fresh, then show the review.
        question = ""
        options = ["", "", ""]
        self.correctIndex = nil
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

#Preview("Add") {
    NavigationStack {
        AddEditQuestionView(draft: QuizDraft())
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}

#Preview("Edit") {
    NavigationStack {
        AddEditQuestionView(draft: QuizDraft.sample, editingIndex: 0)
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
