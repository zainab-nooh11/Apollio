//
//  AddQuestionsView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct AddQuestionsView: View {
    let draft: QuizDraft

    @State private var goToAddQuestion = false
    @State private var goToAI = false
    @State private var goToReview = false

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: L("Add questions"),
                    subtitle: L("\(draft.countText) · Step 2 of 4")
                )

                if draft.questions.isEmpty {
                    Spacer(minLength: AppSpacing.large)
                    emptyState
                    Spacer(minLength: AppSpacing.large)
                } else {
                    filledState
                }
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Create Custom Quiz"))
        .navigationDestination(isPresented: $goToAddQuestion) {
            AddEditQuestionView(draft: draft)
        }
        .navigationDestination(isPresented: $goToAI) {
            // Closing this destination after Continue also closes the review screen.
            GenerateWithAIView(draft: draft) {
                goToAI = false
            }
        }
        .navigationDestination(isPresented: $goToReview) {
            ReviewQuestionsView(draft: draft)
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: AppSpacing.small) {
            Image(systemName: "plus")
                .font(.system(size: 24))
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 64, height: 64)
                .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.card))
                .accessibilityHidden(true)

            Text(L("No questions yet"))
                .font(.appSubheadline.weight(.semibold))
                .foregroundStyle(Color.appTextPrimary)
                .padding(.top, AppSpacing.small)

            Text(L("Add one manually or let AI help you"))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .multilineTextAlignment(.center)

            VStack(spacing: AppSpacing.small) {
                PrimaryButton(title: L("Add question")) {
                    goToAddQuestion = true
                }

                SecondaryButton(title: L("Generate with AI")) {
                    goToAI = true
                }
            }
            .frame(maxWidth: 260)
            .padding(.top, AppSpacing.medium)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: When there are questions

    private var filledState: some View {
        VStack(spacing: AppSpacing.medium) {
            QuizQuestionsCard(draft: draft)

            VStack(spacing: AppSpacing.small) {
                PrimaryButton(title: L("Review questions")) {
                    goToReview = true
                }

                SecondaryButton(title: L("Add another question")) {
                    goToAddQuestion = true
                }

                SecondaryButton(title: L("Generate more with AI")) {
                    goToAI = true
                }
            }
        }
    }
}

#Preview("Empty") {
    NavigationStack {
        AddQuestionsView(draft: QuizDraft())
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}

#Preview("With questions") {
    NavigationStack {
        AddQuestionsView(draft: QuizDraft.sample)
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
