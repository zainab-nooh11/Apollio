//
//  ReviewReportView.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//

import SwiftUI

struct ReviewReportView: View {
    @State private var viewModel: ReviewReportViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ReviewReportViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                if let report = viewModel.report {
                    if let question = viewModel.question, let quiz = viewModel.quiz {
                        questionSection(question, in: quiz)
                    } else {
                        reportedItemCard(for: report)
                    }

                    reportSection(for: report)
                } else if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load this report. Go back and try again."))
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
            if let report = viewModel.report {
                actionButtons(for: report)
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Review Report"))
        .task { await viewModel.load() }
        .confirmationDialog(
            L("Delete this \(viewModel.report?.targetKind.title.lowercased() ?? "item")?"),
            isPresented: $viewModel.isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button(viewModel.deleteActionTitle ?? "Delete", role: .destructive) {
                Task { await viewModel.deleteReportedItem() }
            }
        } message: {
            Text(L("It is deleted and the report is marked as resolved. This can't be undone."))
        }
        .onChange(of: viewModel.didFinish) { _, finished in
            if finished { dismiss() }
        }
    }

    // MARK: Pieces

    /// A reported question: the question and its answers, like the Review Question screen.
    @ViewBuilder
    private func questionSection(_ question: ManagedQuestion, in quiz: ManagedQuiz) -> some View {
        AdminSectionTitle(L("Question"))

        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(masked(question.text))
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                Text(masked(L("Quiz: \(quiz.title) · \(quiz.category)")))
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
                    text: masked(question.options[index]),
                    isCorrect: index == question.correctIndex
                )
            }
        }
    }

    /// A reported quiz, challenge or player (or a question that was already deleted).
    @ViewBuilder
    private func reportedItemCard(for report: ManagedReport) -> some View {
        AdminSectionTitle(report.targetKind.title)

        AppCard {
            HStack(spacing: 12) {
                AdminIconTile(systemImage: icon(for: report.targetKind), size: 56)

                VStack(alignment: .leading, spacing: 2) {
                    Text(masked(report.title))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                    Text(L(report.targetKind.title))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }

                Spacer(minLength: 0)
            }
        }
    }

    /// "REPORT": who reported it, why, and the "Notify the creator" switch.
    @ViewBuilder
    private func reportSection(for report: ManagedReport) -> some View {
        @Bindable var viewModel = viewModel

        AdminSectionTitle(L("Report"))
            .padding(.top, AppSpacing.small)

        AppCard {
            VStack(alignment: .leading, spacing: 2) {
                Text(L(report.reportedByText))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L(report.note))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
            }
            .accessibilityElement(children: .combine)
        }

        // Only for reported quizzes and challenges. Reported players and questions don't get this message.
        if report.targetKind == .quiz || report.targetKind == .challenge {
            AppCard {
                Toggle(isOn: $viewModel.notifyCreator) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Notify the creator"))
                            .font(.appBody)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L(report.targetKind == .quiz
                               ? "The quiz has been removed or changed"
                               : "The challenge has been removed or changed"))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                }
                .tint(Color.brandGreen)
                .onChange(of: viewModel.notifyCreator) {
                    Task { await viewModel.saveNotifyCreator() }
                }
            }
        }
    }

    /// Edit / View (blue), Mark as resolved, Delete (red).
    private func actionButtons(for report: ManagedReport) -> some View {
        VStack(spacing: AppSpacing.small) {
            primaryAction(for: report)

            if !report.isResolved {
                SecondaryButton(title: L("Mark as resolved")) {
                    Task { await viewModel.markResolved() }
                }

                if let deleteTitle = viewModel.deleteActionTitle {
                    AdminDangerButton(title: deleteTitle, isLoading: viewModel.isWorking) {
                        viewModel.isConfirmingDelete = true
                    }
                }
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.bottom, AppSpacing.small)
        .readableContentWidth()
    }

    // MARK: Helpers

    /// The blue button: opens the thing that was reported (each kind has its own screen).
    @ViewBuilder
    private func primaryAction(for report: ManagedReport) -> some View {
        let label = AdminPrimaryLabel(title: viewModel.primaryActionTitle)

        switch report.targetKind {
        case .question:
            NavigationLink(value: QuestionFormRoute(quizID: report.quizID ?? "", questionID: report.targetID)) { label }
                .buttonStyle(.plain)
        case .quiz:
            NavigationLink(value: QuizDetailRoute(quizID: report.targetID)) { label }
                .buttonStyle(.plain)
        case .challenge:
            NavigationLink(value: ChallengeDetailRoute(challengeID: report.targetID)) { label }
                .buttonStyle(.plain)
        case .user:
            NavigationLink(value: UserDetailRoute(userID: report.targetID)) { label }
                .buttonStyle(.plain)
        }
    }

    private func icon(for kind: ReportTargetKind) -> String {
        switch kind {
        case .question:  "questionmark.bubble"
        case .quiz:      "book"
        case .challenge: "trophy"
        case .user:      "person"
        }
    }
}

#Preview("Review report – question") {
    NavigationStack {
        ReviewReportView(viewModel: .init(reportID: "r1", service: MockAdminContentService()))
    }
}

#Preview("Review report – challenge") {
    NavigationStack {
        ReviewReportView(viewModel: .init(reportID: "r4", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
