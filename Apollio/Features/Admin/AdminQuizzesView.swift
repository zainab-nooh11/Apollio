//
//  AdminQuizzesView.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

struct AdminQuizzesView: View {
    @State private var viewModel: AdminQuizzesViewModel

    init(viewModel: AdminQuizzesViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: L("ADMIN"), title: L("Search Quizzes"))

                AppSearchBar(text: $viewModel.searchText, placeholder: L("Search quizzes"))

                Picker(L("Show"), selection: $viewModel.filter) {
                    ForEach(QuizFilter.allCases) { filter in
                        Text(L(filter.title)).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load the quizzes. Pull down to try again."))
                }

                if viewModel.isLoading {
                    ProgressView()
                        .padding(.top, AppSpacing.extraLarge)
                } else if viewModel.visibleQuizzes.isEmpty {
                    EmptyStateView(
                        systemImage: "book.closed",
                        title: L("No quizzes found"),
                        message: L("Try a different search or filter.")
                    )
                } else {
                    AdminListCard {
                        ForEach(viewModel.visibleQuizzes) { quiz in
                            if quiz.id != viewModel.visibleQuizzes.first?.id {
                                AdminRowDivider()
                            }
                            NavigationLink(value: QuizDetailRoute(quizID: quiz.id)) {
                                QuizRow(quiz: quiz)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(L("Tap a quiz to view questions"))
                        .font(.appBody)
                        .foregroundStyle(Color.appTextSecondary)
                        .padding(.top, AppSpacing.small)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await viewModel.load() }
        .appScreenBackground()
        .appNavigationBar(L("Quizzes"))
        .task { await viewModel.load() }
    }
}

private struct QuizRow: View {
    let quiz: ManagedQuiz

    var body: some View {
        HStack(spacing: 12) {
            AdminIconTile(systemImage: "book")

            VStack(alignment: .leading, spacing: 2) {
                Text(masked(quiz.title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Text(masked(L("\(quiz.category) · \(quiz.creatorName) · \(quiz.questionCountText)")))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: AppSpacing.small)

            AdminStatusText(title: quiz.displayStatus.title, color: quiz.displayStatus.color)

            Image(systemName: "chevron.forward")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Quizzes") {
    NavigationStack {
        AdminQuizzesView(viewModel: .init(service: MockAdminContentService()))
    }
}

#Preview("Quizzes – Dark") {
    NavigationStack {
        AdminQuizzesView(viewModel: .init(service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
