//
//  QuizDetailsView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct QuizDetailsView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session
    /// Given by the Create Quiz home screen. Done after publishing uses it.
    @Environment(\.backToCreateQuizHome) private var backToCreateQuizHome

    @State private var draft: QuizDraft
    @State private var goToQuestions = false
    @State private var showDraftSaved = false

    /// Empty for a new quiz, or `QuizDraft(quiz:)` to edit one.
    init(draft: QuizDraft = QuizDraft()) {
        _draft = State(initialValue: draft)
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: L("Quiz details"),
                    subtitle: L("Set the foundation for your quiz.")
                )

                QuizStepProgress(step: 1)

                if let error = draft.categoriesError {
                    categoriesErrorView(error)
                }

                if let error = draft.saveError {
                    ErrorBanner(message: error)
                }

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
        .loadingOverlay(draft.isSaving, message: L("Saving your draft…"))
        .appToast("Draft saved", isPresented: $showDraftSaved)
        .appScreenBackground()
        .appNavigationBar(draft.isEditing ? "Edit Quiz" : "Create Custom Quiz")
        .navigationDestination(isPresented: $goToQuestions) {
            AddQuestionsView(draft: draft)
        }
        .onAppear {
            // Done on the last step uses this to go back to the Create Quiz home screen.
            draft.closeCreator = backToCreateQuizHome
        }
        .task {
            // Load the categories once, when the screen first appears.
            if draft.categories.isEmpty {
                await draft.loadCategories(from: services.categories)
            }
        }
    }

    // MARK: Form card

    private var formCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                AppTextField(
                    title: L("Quiz title"),
                    placeholder: L("Enter a title"),
                    text: $draft.title,
                    autocapitalization: .sentences
                )

                AppTextField(
                    title: L("Description"),
                    placeholder: L("Optional"),
                    text: $draft.details,
                    autocapitalization: .sentences
                )

                categoryPicker

                // Other: the creator types their own category name.
                if draft.isOtherCategory {
                    AppTextField(
                        title: quizText("Category name", "اسم التصنيف"),
                        placeholder: quizText("For example: Cooking", "مثال: الطبخ"),
                        text: $draft.customCategory,
                        autocapitalization: .words
                    )
                }

                QuizSegmentedControl(
                    title: L("Difficulty"),
                    options: Quiz.Difficulty.allCases,
                    selection: $draft.difficulty
                ) { $0.title }

                QuizSegmentedControl(
                    title: L("Time per question"),
                    options: Quiz.timeOptions,
                    selection: $draft.secondsPerQuestion
                ) { seconds in
                    seconds.map { "\($0)s" } ?? "None"
                }

                QuizSegmentedControl(
                    title: L("Visibility"),
                    options: ContentVisibility.allCases,
                    selection: $draft.visibility
                ) { $0.title }
            }
        }
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Category"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)

            Menu {
                ForEach(draft.categories) { category in
                    Button(category.name) {
                        draft.categoryId = category.id
                        // The category was the problem: hide the message.
                        if draft.saveError == "Choose a category" {
                            draft.saveError = nil
                        }
                    }
                }
            } label: {
                HStack {
                    Text(categoryLabel)
                        .font(.appBody)
                        .foregroundStyle(draft.categoryName == nil ? Color.appPlaceholder : Color.appTextPrimary)
                    Spacer()
                    if draft.isLoadingCategories {
                        ProgressView()
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Color.appTextSecondary)
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.field)
                        .strokeBorder(Color.appBorder.opacity(0.6), lineWidth: 1)
                )
            }
            .disabled(draft.isLoadingCategories || draft.categories.isEmpty)
        }
    }

    private var categoryLabel: String {
        if let name = draft.categoryName { return name }
        if draft.isLoadingCategories { return "Loading categories…" }
        if draft.categories.isEmpty && draft.categoriesError == nil { return "No categories yet" }
        return "Select category"
    }

    /// Red banner with a button to try loading the categories again.
    private func categoriesErrorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            ErrorBanner(message: message)
            Button(L("Try again")) {
                Task { await draft.loadCategories(from: services.categories) }
            }
            .font(.appSubheadline.weight(.semibold))
            .foregroundStyle(Color.brandBlueText)
        }
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: draft.isEditing ? L("Next: Questions") : L("Next: Add questions")) {
                goToNextStep()
            }

            SecondaryButton(title: L("Save as draft"), isEnabled: !draft.isSaving) {
                saveDraft()
            }
        }
    }

    /// Checks this step before moving on, so a missing title or category is
    /// shown here instead of only at the end, when publishing.
    private func goToNextStep() {
        if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            draft.saveError = "Add a quiz title"
        } else if draft.categoryId == nil {
            draft.saveError = "Choose a category"
        } else if let problem = draft.customCategoryProblem {
            draft.saveError = problem
        } else {
            draft.saveError = nil
            goToQuestions = true
        }
    }

    private func saveDraft() {
        Task {
            let saved = await draft.save(publish: false, using: services.quizzes, owner: session.currentUser)
            if saved {
                showDraftSaved = true
            }
        }
    }
}

#Preview {
    NavigationStack {
        QuizDetailsView()
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
