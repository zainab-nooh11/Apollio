//
//  SelectQuizView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// Select a Quiz (Figma: SelectAQuiz-MyQuizzes, SelectAQuiz-PublicQuizzes, SearchQuizzes).
/// Search filters the list in place, which replaces Figma's separate search sheet.
struct SelectQuizView: View {
    enum Mode {
        /// From the host flow: choosing a quiz opens Challenge Settings for a new challenge.
        case newChallenge
        /// From Challenge Settings ("Change"), shown in a sheet.
        case change(onSelect: (Quiz, _ categoryName: String) -> Void)
        /// From Create Tournament, shown in a sheet: hands back a new, unsaved challenge.
        case tournament(onSelect: (Challenge) -> Void)
    }

    let mode: Mode
    /// Quizzes already in the tournament being created. Shown with the reason, but can't be chosen.
    let usedQuizIDs: Set<String>
    @State private var viewModel: SelectQuizViewModel

    @Environment(HostNavigator.self) private var navigator
    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var showsQuizCreation = false

    init(quizService: any QuizService, categoryService: any CategoryService, userId: String, mode: Mode,
         usedQuizIDs: Set<String> = []) {
        self.mode = mode
        self.usedQuizIDs = usedQuizIDs
        _viewModel = State(initialValue: SelectQuizViewModel(quizService: quizService,
                                                             categoryService: categoryService, userId: userId))
    }

    private var isSheet: Bool {
        if case .newChallenge = mode { return false }
        return true
    }

    private var isChangingQuiz: Bool {
        if case .change = mode { return true }
        return false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(title: L("Choose your quiz"), subtitle: L("Pick a published quiz for your challenge."))

                AppSearchBar(text: $viewModel.searchText,
                             placeholder: viewModel.source == .mine ? L("Search my quizzes") : L("Search public quizzes"))

                Picker(L("Quizzes"), selection: $viewModel.source) {
                    ForEach(SelectQuizViewModel.Source.allCases) { Text(L($0.title)).tag($0) }
                }
                .pickerStyle(.segmented)
                .controlSize(.large)

                content
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .appScreenBackground()
        .appNavigationBar(isChangingQuiz ? "Change Quiz" : "Select a Quiz")
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                ToolbarIconButton(systemImage: "plus", label: "Create a quiz", action: createQuiz)
            }
        }
        // Ejlal's Create Custom Quiz flow, used as is. Her publish doesn't save yet; once it does,
        // the new quiz appears here because My Quizzes reloads when the sheet closes.
        .sheet(isPresented: $showsQuizCreation, onDismiss: {
            Task { await viewModel.load(force: true) }
        }) {
            NavigationStack {
                QuizDetailsView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel", systemImage: "xmark") { showsQuizCreation = false }
                        }
                    }
            }
        }
        .task(id: viewModel.source) { await viewModel.load() }
        .refreshable { await viewModel.load(force: true) }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.extraLarge)
        } else if let message = viewModel.errorMessage, !viewModel.hasLoadedCurrentSource {
            EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load quizzes",
                           message: message, actionTitle: L("Try Again")) {
                Task { await viewModel.load(force: true) }
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.visibleQuizzes.isEmpty {
            emptyState
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.medium)
        } else {
            AppCard {
                // Same 18pt gap at the card's edges and on both sides of each divider (as Host Dashboard).
                LazyVStack(spacing: AppSpacing.small) {
                    let quizzes = viewModel.visibleQuizzes
                    ForEach(quizzes) { quiz in
                        if usedQuizIDs.contains(quiz.id) {
                            HostActionRow(systemImage: "book", title: quiz.title,
                                          subtitle: viewModel.subtitle(for: quiz),
                                          disabledReason: "Already in this tournament")
                        } else {
                            Button { select(quiz) } label: {
                                HostActionRow(systemImage: "book", title: quiz.title,
                                              subtitle: viewModel.subtitle(for: quiz))
                            }
                            .reportOnLongPress(ReportTarget(kind: .quiz, id: quiz.id, title: quiz.title),
                                               service: PlayerReporting.service)
                            .accessibilityHint(L("Selects this quiz"))
                        }
                        if quiz.id != quizzes.last?.id {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .padding(.vertical, -AppSpacing.small)
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if viewModel.isSearching {
            EmptyStateView(systemImage: "magnifyingglass", title: "No quizzes found",
                           message: L("No quizzes match “\(InputValidator.trimmed(viewModel.searchText))”. Try a different name."))
        } else if viewModel.source == .mine {
            EmptyStateView(systemImage: "book",
                           title: L("No quizzes to host yet"),
                           message: viewModel.myDraftCount > 0
                               ? "Publish one of your drafts in Create Quiz, or pick a public quiz."
                               : "Create a quiz first, or pick one from Public Quizzes.",
                           actionTitle: L("Create a Quiz"), action: createQuiz)
        } else {
            EmptyStateView(systemImage: "globe", title: "No public quizzes yet",
                           message: L("Public quizzes from other players will appear here."))
        }
    }

    private func select(_ quiz: Quiz) {
        let categoryName = viewModel.categoryName(for: quiz)
        switch mode {
        case .change(let onSelect):
            onSelect(quiz, categoryName)
            dismiss()
        case .newChallenge:
            guard let challenge = newChallenge(with: quiz, categoryName: categoryName) else { return }
            navigator.push(.settings(challenge))
        case .tournament(let onSelect):
            guard let challenge = newChallenge(with: quiz, categoryName: categoryName) else { return }
            onSelect(challenge)
        }
    }

    private func newChallenge(with quiz: Quiz, categoryName: String) -> Challenge? {
        guard let host = session.currentUser else { return nil }
        return Challenge(id: services.challenges.newChallengeID(), quiz: quiz, categoryName: categoryName, host: host)
    }

    private func createQuiz() {
        showsQuizCreation = true
    }
}

#Preview("Light") {
    NavigationStack {
        SelectQuizView(quizService: MockQuizService(), categoryService: MockCategoryService(),
                       userId: "player-001", mode: .newChallenge)
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack {
        SelectQuizView(quizService: MockQuizService(), categoryService: MockCategoryService(),
                       userId: "player-001", mode: .newChallenge)
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
    .preferredColorScheme(.dark)
}
