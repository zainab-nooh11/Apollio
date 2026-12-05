//
//  QuizSegmentedControl.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct QuizDetailsView: View {
    @State private var draft = QuizDraft()

    @State private var quizTitle = ""
    @State private var quizDescription = ""
    @State private var category: String? = nil
    @State private var difficulty = "Easy"
    @State private var timePerQuestion = "10s"
    @State private var visibility = "Public"
    @State private var goToQuestions = false

    private let categories = ["Bahrain", "History", "Science", "Sports", "General"]

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: "QUIZ CREATOR",
                    title: "Quiz details",
                    subtitle: "Set the foundation for your quiz."
                )

                QuizStepProgress(step: 1)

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
        .appNavigationBar("Create Custom Quiz")
        .navigationDestination(isPresented: $goToQuestions) {
            AddQuestionsView(draft: draft)
        }
    }

    // MARK: Form card

    private var formCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                AppTextField(
                    title: "Quiz title",
                    placeholder: "Enter a title",
                    text: $quizTitle,
                    autocapitalization: .sentences
                )

                AppTextField(
                    title: "Description",
                    placeholder: "Optional",
                    text: $quizDescription,
                    autocapitalization: .sentences
                )

                categoryPicker

                QuizSegmentedControl(
                    title: "Difficulty",
                    options: ["Easy", "Medium", "Hard"],
                    selection: $difficulty
                )

                QuizSegmentedControl(
                    title: "Time per question",
                    options: ["10s", "20s", "30s", "None"],
                    selection: $timePerQuestion
                )

                QuizSegmentedControl(
                    title: "Visibility",
                    options: ["Public", "Private"],
                    selection: $visibility
                )
            }
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Category")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)

            Menu {
                ForEach(categories, id: \.self) { name in
                    Button(name) { category = name }
                }
            } label: {
                HStack {
                    Text(category ?? "Select category")
                        .font(.appBody)
                        .foregroundStyle(category == nil ? Color.appPlaceholder : Color.appTextPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.field)
                        .strokeBorder(Color.appBorder.opacity(0.6), lineWidth: 1)
                )
            }
        }
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: "Next: Add questions") {
                saveDetails()
                goToQuestions = true
            }

            SecondaryButton(title: "Save as draft") {
                // Later: save the quiz as a draft.
            }
        }
    }

    /// Copies what the user chose into the shared draft, so the next screens can use it.
    private func saveDetails() {
        draft.title = quizTitle
        draft.details = quizDescription
        draft.category = category
        draft.difficulty = difficulty
        draft.timePerQuestion = timePerQuestion
        draft.visibility = visibility
    }
}

#Preview {
    NavigationStack {
        QuizDetailsView()
    }
}
