//
//  CreateQuizHomeView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Root screen of the Create Quiz tab. MainTabView already puts each tab in its
/// own NavigationStack, so this screen must not add another one: two stacks
/// inside each other break the back button.
struct CreateQuizHomeView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session

    @State private var viewModel = CreateQuizHomeViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                toolsSection
            }
        }
        .scrollEdgeEffectHidden(true, for: .top)
        .appScreenBackground()
        .appNavigationBar(L("Create Quiz"))
        .toolbarColorScheme(.dark, for: .navigationBar)
        // Runs every time the screen appears, so the numbers update after you create a quiz.
        .task {
            await viewModel.load(quizService: services.quizzes, ownerId: session.currentUser?.id)
        }
    }

    // MARK: Header (title + stats)

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("QUIZ CREATOR"))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)

            Text(L("Create your own quiz"))
                .font(.appLargeTitle)
                .foregroundStyle(.white)
                .padding(.top, 2)
                .accessibilityAddTraits(.isHeader)

            Text(L("Write it yourself or start with AI."))
                .font(.appFootnote)
                .foregroundStyle(.white)
                .padding(.top, 4)

            statsRow
                .padding(.top, AppSpacing.large)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.medium)
        .readableContentWidth()
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36, style: .continuous)
                .fill(LinearGradient(
                    colors: [.brandBlue, Color.brandBlue.opacity(0.7)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .padding(.top, -140)
        }
    }

    private var statsRow: some View {
        HStack(spacing: AppSpacing.small) {
            QuizStatCard(value: viewModel.text(for: viewModel.totalCount), title: L("My quizzes"))
            QuizStatCard(value: viewModel.text(for: viewModel.draftCount), title: L("Drafts"),
                         valueColor: .statusDraftText)
            QuizStatCard(value: viewModel.text(for: viewModel.publishedCount), title: L("Published"),
                         valueColor: .statusLiveText)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Creator tools

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(L("Creator tools"))
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .padding(.top, AppSpacing.large)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                NavigationLink {
                    QuizDetailsView()
                } label: {
                    QuizToolRow(systemImage: "plus",
                                title: L("Create Custom Quiz"),
                                subtitle: L("Write questions manually"))
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    MyQuizzesView(quizService: services.quizzes,
                                  ownerId: session.currentUser?.id ?? "")
                } label: {
                    QuizToolRow(systemImage: "book",
                                title: L("Manage Your Quizzes"),
                                subtitle: L("Edit, filter, duplicate, or delete"))
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    // Pick a published quiz, then Share quiz on its summary.
                    MyQuizzesView(quizService: services.quizzes,
                                  ownerId: session.currentUser?.id ?? "",
                                  filter: .published)
                } label: {
                    QuizToolRow(systemImage: "point.3.connected.trianglepath.dotted",
                                title: L("Share Your Quiz"),
                                subtitle: L("Share a quiz with its code"))
                }
                .buttonStyle(.plain)
            }
            .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
            .appCardShadow()
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.bottom, AppSpacing.extraLarge)
        .readableContentWidth()
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.appBorder)
            .frame(height: 0.5)
            .padding(.horizontal, AppSpacing.medium)
    }
}

#Preview {
    // In the app, MainTabView gives this screen its NavigationStack.
    NavigationStack {
        CreateQuizHomeView()
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
