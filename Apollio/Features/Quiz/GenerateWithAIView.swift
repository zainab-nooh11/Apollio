//
//  GenerateWithAIView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Create with AI assist (Figma: AddQuestionsWithAI, -TopicRequired, -Loading).
struct GenerateWithAIView: View {
    @State private var viewModel: GenerateWithAIViewModel
    /// Called after Continue, so Add questions can close the AI screens.
    let onDone: () -> Void

    init(draft: QuizDraft, generator: any QuizQuestionGenerator = QuestionGenerators.current(),
         onDone: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: GenerateWithAIViewModel(draft: draft, generator: generator))
        self.onDone = onDone
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: L("Create with AI assist"),
                    subtitle: L("Use a topic or paste your own notes.")
                )

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message)
                }

                formCard
            }
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: L("Generate questions"), isEnabled: !viewModel.isGenerating) {
                Task { await viewModel.generate() }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.top, AppSpacing.small)
            .padding(.bottom, AppSpacing.small)
            .frame(maxWidth: AppLayout.maxFormWidth)
            .frame(maxWidth: .infinity)
        }
        .loadingOverlay(viewModel.isGenerating, message: L("Generating questions…"))
        .scrollDismissesKeyboard(.interactively)
        .appScreenBackground()
        .appNavigationBar(L("Generate with AI"))
        .navigationDestination(isPresented: $viewModel.goToReview) {
            ReviewGeneratedQuestionsView(viewModel: viewModel, onDone: onDone)
        }
    }

    private var formCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                AppTextField(
                    title: L("Topic or prompt"),
                    placeholder: L("Enter a topic"),
                    text: $viewModel.topic,
                    errorMessage: viewModel.topicError,
                    autocapitalization: .sentences
                )

                AppTextField(
                    title: L("Paste notes"),
                    placeholder: L("Paste notes"),
                    text: $viewModel.notes,
                    autocapitalization: .sentences
                )

                QuizSegmentedControl(
                    title: L("Number of questions"),
                    options: GenerateWithAIViewModel.countOptions,
                    selection: $viewModel.count
                ) { "\($0)" }

                QuizSegmentedControl(
                    title: L("Language"),
                    options: GenerateWithAIViewModel.languageOptions,
                    selection: $viewModel.language
                ) { GenerateWithAIViewModel.languageTitle($0) }

                QuizSegmentedControl(
                    title: L("Difficulty"),
                    options: Quiz.Difficulty.allCases,
                    selection: $viewModel.difficulty
                ) { $0.title }

                QuizSegmentedControl(
                    title: L("Question type"),
                    options: GeneratedQuestionType.allCases,
                    selection: $viewModel.type
                ) { $0.title }
            }
        }
    }
}

#Preview {
    NavigationStack {
        GenerateWithAIView(draft: QuizDraft(), generator: MockQuestionGenerator())
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
