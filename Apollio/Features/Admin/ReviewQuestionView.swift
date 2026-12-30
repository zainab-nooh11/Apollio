//
//  ReviewQuestionView.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

struct ReviewQuestionView: View {
    @State private var viewModel: ReviewQuestionViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ReviewQuestionViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                if let quiz = viewModel.quiz, let question = viewModel.question {
                    AdminSectionTitle(L("Question"))

                    AppCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(question.text)
                                .font(.appHeadline)
                                .foregroundStyle(Color.appTextPrimary)
                            Text("\(L("Quiz")): \(quiz.title) · \(quiz.category)")
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextPrimary)
                        }
                    }

                    AdminSectionTitle(L("Answers"))
                        .padding(.top, AppSpacing.small)

                    VStack(spacing: AppSpacing.small) {
                        ForEach(question.options.indices, id: \.self) { index in
                            AnswerRow(
                                letter: QuestionFormViewModel.letter(index),
                                text: question.options[index],
                                isCorrect: index == question.correctIndex
                            )
                        }
                    }
                } else if viewModel.loadFailed || (viewModel.quiz != nil && viewModel.question == nil) {
                    ErrorBanner(message: L("This question no longer exists. Go back and try again."))
                } else {
                    ProgressView().padding(.top, AppSpacing.extraLarge)
                }

                if let actionError = viewModel.actionError {
                    ErrorBanner(message: actionError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .safeAreaInset(edge: .bottom) {
            if viewModel.question != nil {
                VStack(spacing: AppSpacing.small) {
                    NavigationLink(value: QuestionFormRoute(quizID: viewModel.quizID, questionID: viewModel.questionID)) {
                        AdminPrimaryLabel(title: L("Edit Question"))
                    }
                    .buttonStyle(.plain)

                    AdminDangerButton(title: L("Delete Question"), isLoading: viewModel.isWorking) {
                        viewModel.isConfirmingDelete = true
                    }
                }
                .padding(.horizontal, AppSpacing.medium)
                .padding(.bottom, AppSpacing.small)
                .readableContentWidth()
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Review Question"))
        .task { await viewModel.load() }
        .confirmationDialog(L("Delete this question?"), isPresented: $viewModel.isConfirmingDelete, titleVisibility: .visible) {
            Button(L("Delete Question"), role: .destructive) {
                Task { await viewModel.deleteQuestion() }
            }
        } message: {
            Text(L("The question is removed from the quiz. This can't be undone."))
        }
        .onChange(of: viewModel.didDelete) { _, deleted in
            if deleted { dismiss() }
        }
    }
}

/// One answer: letter tile + text. The correct one is green with a check mark.
    struct AnswerRow: View {
    let letter: String
    let text: String
    let isCorrect: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(letter)
                .font(.appSubheadline.weight(.bold))
                .foregroundStyle(isCorrect ? Color.appOnAccent : Color.appTextPrimary)
                .frame(width: 32, height: 32)
                .background(isCorrect ? Color.brandGreen : Color.appFieldFill, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)

            Text(L(text))
                .font(.appBody)
                .foregroundStyle(Color.appTextPrimary)

            Spacer(minLength: AppSpacing.small)

            if isCorrect {
                Image(systemName: "checkmark")
                    .font(.appSubheadline)
                    .foregroundStyle(Color.brandGreen)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: AppRadius.field)
                .fill(isCorrect ? Color.brandGreen.opacity(0.15) : Color.appSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.field)
                .stroke(isCorrect ? Color.brandGreen : Color.appBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Answer \(letter), \(text)\(isCorrect ? ", correct answer" : "")")
    }
}

#Preview("Review question") {
    NavigationStack {
        ReviewQuestionView(viewModel: .init(quizID: "q1", questionID: "q1-1", service: MockAdminContentService()))
    }
}

#Preview("Review question – Dark") {
    NavigationStack {
        ReviewQuestionView(viewModel: .init(quizID: "q1", questionID: "q1-1", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
