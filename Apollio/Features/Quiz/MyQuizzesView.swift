//
//  MyQuizzesView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Manage Your Quizzes (Figma: ManageYourQuizzes). Lists the user's own quizzes
/// with search, status filters and sorting.
struct MyQuizzesView: View {
    @Environment(AppServices.self) private var services
    /// Given by the Create Quiz home screen, passed on to the screens opened here.
    @Environment(\.backToCreateQuizHome) private var backToCreateQuizHome

    @State private var viewModel: MyQuizzesViewModel
    @State private var goToCreate = false
    @State private var showsDeletedToast = false

    /// `filter` picks the starting tab, e.g. `.published` from "Share Your Quiz".
    init(quizService: any QuizService, ownerId: String, filter: MyQuizzesViewModel.Filter = .all) {
        _viewModel = State(initialValue: MyQuizzesViewModel(quizService: quizService, ownerId: ownerId,
                                                            filter: filter))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(title: L("Manage Your Quizzes"))

                AppSearchBar(text: $viewModel.searchText, placeholder: L("Search quizzes"))

                Picker(L("Show"), selection: $viewModel.filter) {
                    ForEach(MyQuizzesViewModel.Filter.allCases) { filter in
                        Text(L(filter.title)).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(.large)

                if let message = viewModel.errorMessage, viewModel.hasLoaded {
                    ErrorBanner(message: message)
                }

                content
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.snappy, value: viewModel.filter)
        }
        .scrollDismissesKeyboard(.interactively)
        .appScreenBackground()
        .appNavigationBar(L("My Quizzes"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu
            }
            ToolbarItem(placement: .topBarTrailing) {
                ToolbarIconButton(systemImage: "plus", label: "Create quiz") {
                    goToCreate = true
                }
            }
        }
        .navigationDestination(isPresented: $goToCreate) {
            QuizDetailsView()
                .environment(\.backToCreateQuizHome, backToCreateQuizHome)
        }
        // Runs every time the screen appears, so a quiz you just made shows up.
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
        .appToast("Quiz deleted", isPresented: $showsDeletedToast)
    }

    // MARK: Sort

    private var sortMenu: some View {
        Menu {
            Picker(L("Sort by"), selection: $viewModel.sort) {
                ForEach(MyQuizzesViewModel.Sort.allCases) { sort in
                    Text(L(sort.title)).tag(sort)
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
        .tint(Color.primary)
        .accessibilityLabel(L("Sort quizzes"))
    }

    // MARK: List

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.extraLarge)
        } else if let message = viewModel.errorMessage, !viewModel.hasLoaded {
            EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load quizzes",
                           message: message, actionTitle: L("Try Again")) {
                Task { await viewModel.load() }
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.visibleQuizzes.isEmpty {
            let empty = viewModel.emptyState
            EmptyStateView(systemImage: "book", title: empty.title, message: empty.message,
                           actionTitle: viewModel.quizzes.isEmpty ? "Create Quiz" : nil) {
                goToCreate = true
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.large)
        } else {
            quizList
        }
    }

    /// White card with one row per quiz, like the Figma.
    private var quizList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.visibleQuizzes.enumerated()), id: \.element.id) { index, quiz in
                if index > 0 {
                    Rectangle()
                        .fill(Color.appBorder)
                        .frame(height: 0.5)
                        .padding(.horizontal, AppSpacing.medium)
                }
                NavigationLink {
                    QuizSummaryView(quiz: quiz, quizService: services.quizzes,
                                    categoryService: services.categories) {
                        showsDeletedToast = true
                    }
                    .environment(\.backToCreateQuizHome, backToCreateQuizHome)
                } label: {
                    MyQuizRow(quiz: quiz)
                }
                .buttonStyle(.plain)
            }
        }
        .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
        .appCardShadow()
    }
}

/// One quiz: icon, title, details line and status.
private struct MyQuizRow: View {
    let quiz: Quiz

    /// "12 questions · 348 plays" for published, "8 questions · Edited 2 days ago" for drafts.
    private var detailsText: String {
        switch quiz.status {
        case .published:
            return L("\(quiz.questionCountText) · \(quiz.playCount) \(quiz.playCount == 1 ? "play" : "plays")")
        case .draft:
            guard let updatedAt = quiz.updatedAt else { return quiz.questionCountText }
            return L("\(quiz.questionCountText) · Edited \(updatedAt.formatted(.relative(presentation: .named, unitsStyle: .abbreviated)))")
        case .removed:
            return L("\(quiz.questionCountText) · Removed by an administrator")
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "book")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 40, height: 40)
                .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.field))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.title)
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                Text(detailsText)
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: AppSpacing.small)

            QuizStatusLabel(status: quiz.status)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Coloured status text (Figma: Published green, Draft yellow). Removed is red.
struct QuizStatusLabel: View {
    let status: Quiz.Status

    private var title: String {
        switch status {
        case .draft:     "Draft"
        case .published: "Published"
        case .removed:   "Removed"
        }
    }

    private var color: Color {
        switch status {
        case .draft:     .statusDraftText
        case .published: .statusLiveText
        case .removed:   .appError
        }
    }

    var body: some View {
        Text(L(title))
            .font(.appFootnote.weight(.medium))
            .foregroundStyle(color)
    }
}

#Preview {
    NavigationStack {
        MyQuizzesView(quizService: MockQuizService(), ownerId: "player-001")
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
