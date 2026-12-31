//
//  QuizSummaryView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Quiz Summary (Figma: QuizSummary, Delete quiz?, Toasts).
/// Statistics, then edit, share, duplicate and delete.
struct QuizSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppServices.self) private var services
    /// Given by the Create Quiz home screen, passed on to Edit quiz.
    @Environment(\.backToCreateQuizHome) private var backToCreateQuizHome

    @State private var viewModel: QuizSummaryViewModel
    /// Tells My Quizzes the quiz was deleted, so it can show the toast.
    let onDeleted: () -> Void

    init(quiz: Quiz, quizService: any QuizService, categoryService: any CategoryService,
         onDeleted: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: QuizSummaryViewModel(quiz: quiz, quizService: quizService,
                                                              categoryService: categoryService))
        self.onDeleted = onDeleted
    }

    private var quiz: Quiz { viewModel.quiz }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(title: quiz.title)

                if viewModel.isRemoved {
                    ErrorBanner(message: L("An administrator removed this quiz. You can still delete it."))
                }

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message)
                }

                quizCard

                statsList

                actionButtons
                    .padding(.top, AppSpacing.small)
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .loadingOverlay(viewModel.isWorking, message: viewModel.workingMessage)
        .appToast("Quiz duplicated", isPresented: $viewModel.showsDuplicatedToast)
        .appScreenBackground()
        .appNavigationBar(L("Quiz Summary"))
        // Runs every time the screen appears, so it shows your edits when you come back.
        .task { await viewModel.refresh() }
        .alert(L("Delete quiz?"), isPresented: $viewModel.showsDeleteConfirm) {
            Button(L("Cancel"), role: .cancel) { }
            Button(L("Delete quiz"), role: .destructive) {
                Task {
                    if await viewModel.delete() {
                        onDeleted()
                        dismiss()
                    }
                }
            }
        } message: {
            Text(L("This will permanently delete “\(quiz.title)”. This can't be undone."))
        }
    }

    // MARK: Quiz card

    private var quizCard: some View {
        HStack(spacing: AppSpacing.medium) {
            Image(systemName: viewModel.isRemoved ? "flag" : "book")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 56, height: 56)
                .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.field))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(quiz.title)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L(viewModel.detailsText))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }

            Spacer(minLength: 0)
        }
        .padding(AppSpacing.medium)
        .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
        .appCardShadow()
        .accessibilityElement(children: .combine)
    }

    // MARK: Statistics

    private var statsList: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            StatRow(title: L("Total plays"), value: "\(quiz.playCount)")
            StatRow(title: L("Questions"), value: "\(quiz.questions.count)")
            // These need challenge results (Feature 4) or a rating feature, which don't exist yet.
            StatRow(title: L("Average score"), value: "—")
            StatRow(title: L("Rating"), value: "—")
            StatRow(title: L("Hardest question"), value: "—")

            Text(L("Average score, rating and hardest question will appear once players finish challenges with this quiz."))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
        }
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            if !viewModel.isRemoved {
                NavigationLink {
                    // Opens the creator screens filled with this quiz. Saving updates it.
                    QuizDetailsView(draft: QuizDraft(quiz: quiz))
                        .environment(\.backToCreateQuizHome, backToCreateQuizHome)
                } label: {
                    buttonLabel(L("Edit quiz"))
                }
                .buttonStyle(.plain)

                NavigationLink {
                    ShareQuizView(quiz: quiz, quizService: services.quizzes)
                } label: {
                    Text(L("Share quiz"))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appPrimaryButtonText)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Capsule().fill(Color.appPrimaryButton))
                        .appButtonShadow()
                }
                .buttonStyle(.plain)

                SecondaryButton(title: L("Duplicate"), isEnabled: !viewModel.isWorking) {
                    Task { await viewModel.duplicate() }
                }
            }

            Button {
                viewModel.showsDeleteConfirm = true
            } label: {
                Text(L("Delete quiz"))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appError)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().fill(Color.appErrorBackground))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isWorking)
        }
    }

    /// Same look as SecondaryButton, for links that open another screen.
    private func buttonLabel(_ title: String) -> some View {
        Text(L(title))
            .font(.appHeadline)
            .foregroundStyle(Color.brandBlueText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appSurface))
            .overlay(Capsule().stroke(Color.appBorder, lineWidth: 1))
    }
}

/// One white row: title on the left, value on the right (Figma: Total plays 348).
private struct StatRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(L(title))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextPrimary)
            Spacer()
            Text(value)
                .font(.appSubheadline.weight(.semibold))
                .foregroundStyle(Color.appTextPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, AppSpacing.medium)
        .frame(minHeight: 48)
        .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appSurface))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        QuizSummaryView(quiz: Quiz.samples[0], quizService: MockQuizService(),
                        categoryService: MockCategoryService())
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
