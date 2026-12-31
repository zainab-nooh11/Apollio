//
//  ReviewGeneratedQuestionsView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Review generated questions (Figma: ReviewAIGeneratedQuestions).
/// Each question can be added (kept), edited, deleted or redone.
struct ReviewGeneratedQuestionsView: View {
    @Bindable var viewModel: GenerateWithAIViewModel
    let onDone: () -> Void

    private var questions: [Question] { viewModel.results.questions }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: L("Review generated questions"),
                    subtitle: L("\(questions.count) generated · Add, edit, delete or redo each one.")
                )

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message)
                }

                Text(L("AI can make mistakes. Check each question and answer before adding it."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)

                if questions.isEmpty {
                    EmptyStateView(systemImage: "sparkles", title: "No questions left",
                                   message: L("Go back and generate a new set."))
                        .frame(maxWidth: .infinity)
                } else {
                    ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                        GeneratedQuestionCard(
                            number: index + 1,
                            question: question,
                            isSelected: viewModel.isSelected(question),
                            isRedoing: viewModel.redoingID == question.id,
                            editDestination: AddEditQuestionView(draft: viewModel.results, editingIndex: index),
                            onToggle: { viewModel.toggleSelected(question) },
                            onDelete: { withAnimation { viewModel.delete(question) } },
                            onRedo: { Task { await viewModel.redo(question) } }
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: continueTitle, isEnabled: viewModel.selectedCount > 0) {
                viewModel.addSelectedToQuiz()
                onDone()
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.top, AppSpacing.small)
            .padding(.bottom, AppSpacing.small)
            .frame(maxWidth: AppLayout.maxFormWidth)
            .frame(maxWidth: .infinity)
        }
        .appScreenBackground()
        .appNavigationBar(L("AI Assist"))
    }

    private var continueTitle: String {
        let count = viewModel.selectedCount
        return count == 0 ? L("Continue") : L("Continue · Add \(count) \(count == 1 ? "question" : "questions")")
    }
}

/// One generated question with its four actions (Figma: Add, Edit, Delete, Redo).
private struct GeneratedQuestionCard<EditDestination: View>: View {
    let number: Int
    let question: Question
    let isSelected: Bool
    let isRedoing: Bool
    let editDestination: EditDestination
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onRedo: () -> Void

    private var numberText: String {
        number < 10 ? "0\(number)" : "\(number)"
    }

    private var typeText: String {
        question.type == .trueFalse ? "True or false" : "Multiple choice"
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(numberText) · \(question.text)")
                            .font(.appSubheadline.weight(.semibold))
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L("\(typeText) · Answer: \(question.correctAnswer ?? "—")"))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                    Spacer(minLength: AppSpacing.small)
                    if isRedoing {
                        ProgressView()
                    } else {
                        Text(L("Ready"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.appTextSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.appFieldFill))
                    }
                }

                HStack(spacing: 6) {
                    Button(action: onToggle) {
                        chip(isSelected ? "Added" : "Add",
                             text: isSelected ? Color.appPrimaryButtonText : Color.brandBlueText,
                             fill: isSelected ? Color.appPrimaryButton : Color.appSurface,
                             bordered: !isSelected)
                    }
                    .accessibilityAddTraits(isSelected ? .isSelected : [])

                    NavigationLink {
                        editDestination
                    } label: {
                        chip("Edit", text: Color.brandBlueText, fill: Color.appSurface, bordered: true)
                    }

                    Button(action: onDelete) {
                        chip("Delete", text: Color.appError, fill: Color.appErrorBackground, bordered: false)
                    }

                    Button(action: onRedo) {
                        chip("Redo", text: Color.brandBlueText, fill: Color.appSurface, bordered: true)
                    }
                }
                .buttonStyle(.plain)
                .disabled(isRedoing)
            }
        }
        .opacity(isSelected ? 1 : 0.7)
    }

    private func chip(_ title: String, text: Color, fill: Color, bordered: Bool) -> some View {
        Text(L(title))
            .font(.appFootnote.weight(.semibold))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(Capsule().fill(fill))
            .overlay(Capsule().stroke(Color.appBorder, lineWidth: bordered ? 1 : 0))
    }
}

#Preview {
    let viewModel = GenerateWithAIViewModel(draft: QuizDraft(), generator: MockQuestionGenerator())
    viewModel.results.questions = QuizDraft.sample.questions
    viewModel.selectedIDs = Set(viewModel.results.questions.map(\.id))
    return NavigationStack {
        ReviewGeneratedQuestionsView(viewModel: viewModel, onDone: {})
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
