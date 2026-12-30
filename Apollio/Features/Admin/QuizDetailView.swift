//
//  QuizDetailView.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

struct QuizDetailView: View {
    @State private var viewModel: QuizDetailViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: QuizDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                if let quiz = viewModel.quiz {
                    if viewModel.isEditing {
                        QuizEditSection(viewModel: viewModel, quiz: quiz)
                    } else {
                        QuizOverviewSection(viewModel: viewModel, quiz: quiz)
                    }
                } else if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load this quiz. Go back and try again."))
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
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if viewModel.isEditing {
                PrimaryButton(title: L("Save Changes"), isLoading: viewModel.isWorking) {
                    Task { await viewModel.saveChanges() }
                }
                .padding(.horizontal, AppSpacing.medium)
                .padding(.bottom, AppSpacing.small)
                .readableContentWidth()
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Quiz Details"))
        .task { await viewModel.load() }
        .confirmationDialog(L("Delete this quiz?"), isPresented: $viewModel.isConfirmingDelete, titleVisibility: .visible) {
            Button(L("Delete Quiz"), role: .destructive) {
                Task { await viewModel.deleteQuiz() }
            }
        } message: {
            Text(L("The quiz will be marked as removed and players won't see it any more."))
        }
        .onChange(of: viewModel.didDelete) { _, deleted in
            if deleted { dismiss() }
        }
    }
}

// MARK: - View mode

private struct QuizOverviewSection: View {
    let viewModel: QuizDetailViewModel
    let quiz: ManagedQuiz

    var body: some View {
        // Header card: icon, category, title, creator, status
        AppCard {
            HStack(spacing: 12) {
                AdminIconTile(systemImage: "book", size: 72)

                VStack(alignment: .leading, spacing: 2) {
                    Text(masked(quiz.category).uppercased())
                        .font(.caption2)
                        .foregroundStyle(Color.brandGold)
                    Text(masked(quiz.title))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                    Text("\(L("Created By")) \(quiz.creatorName)")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextPrimary)
                }

                Spacer(minLength: AppSpacing.small)

                AdminStatusText(title: quiz.displayStatus.title, color: quiz.displayStatus.color)
            }
        }

        HStack(spacing: AppSpacing.small) {
            AdminStatTile(value: quiz.questions.count, title: L("Questions"))
            AdminStatTile(value: quiz.challenges, title: L("Challenges"))
            AdminStatTile(value: quiz.reports, title: L("Reports"))
        }
        .fixedSize(horizontal: false, vertical: true)

        AdminSectionTitle(L("Questions"))
            .padding(.top, AppSpacing.small)

        QuestionList(quiz: quiz)

        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: L("Edit Quiz")) { viewModel.startEditing() }

            if quiz.status != .removed {
                AdminDangerButton(title: L("Delete Quiz"), isLoading: viewModel.isWorking) {
                    viewModel.isConfirmingDelete = true
                }
            }
        }
        .padding(.top, AppSpacing.small)
    }
}

// MARK: - Edit mode

private struct QuizEditSection: View {
    @Bindable var viewModel: QuizDetailViewModel
    let quiz: ManagedQuiz

    var body: some View {
        AppCard {
            VStack(spacing: AppSpacing.medium) {
                AppTextField(
                    title: L("Quiz Name"),
                    placeholder: L("Enter quiz name"),
                    text: $viewModel.nameDraft,
                    errorMessage: viewModel.nameError,
                    autocapitalization: .words
                )
                .onChange(of: viewModel.nameDraft) { viewModel.nameError = nil }

                AppTextField(
                    title: L("Category"),
                    placeholder: L("Enter category"),
                    text: $viewModel.categoryDraft,
                    errorMessage: viewModel.categoryError,
                    autocapitalization: .words
                )
                .onChange(of: viewModel.categoryDraft) { viewModel.categoryError = nil }
            }
        }

        AdminSectionTitle(L("Questions"))
            .padding(.top, AppSpacing.small)

        QuestionList(quiz: quiz)

        NavigationLink(value: QuestionFormRoute(quizID: quiz.id, questionID: nil)) {
            AdminSecondaryLabel(title: L("Add Question"))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared: the list of questions

private struct QuestionList: View {
    let quiz: ManagedQuiz

    var body: some View {
        if quiz.questions.isEmpty {
            AppCard {
                Text(L("This quiz has no questions yet."))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextSecondary)
            }
        } else {
            AdminListCard {
                ForEach(quiz.questions) { question in
                    if question.id != quiz.questions.first?.id {
                        AdminRowDivider()
                    }
                    NavigationLink(value: ReviewQuestionRoute(quizID: quiz.id, questionID: question.id)) {
                        HStack {
                            Text(masked(question.text))
                                .font(.appBody)
                                .foregroundStyle(Color.appTextPrimary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: AppSpacing.small)
                            Image(systemName: "chevron.forward")
                                .font(.appFootnote.weight(.semibold))
                                .foregroundStyle(Color.appTextSecondary)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, AppSpacing.medium)
                        .padding(.vertical, 14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

#Preview("Quiz detail") {
    NavigationStack {
        QuizDetailView(viewModel: .init(quizID: "q1", service: MockAdminContentService()))
    }
}

#Preview("Quiz detail – Dark") {
    NavigationStack {
        QuizDetailView(viewModel: .init(quizID: "q1", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
