//
//  CreateQuizHomeView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct CreateQuizHomeView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    toolsSection
                }
            }
            .scrollEdgeEffectHidden(true, for: .top)
            .appScreenBackground()
            .appNavigationBar("Create Quiz")
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    // MARK: Header (title + stats)

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("QUIZ CREATOR")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)

            Text("Create your own quiz")
                .font(.appLargeTitle)
                .foregroundStyle(.white)
                .padding(.top, 2)
                .accessibilityAddTraits(.isHeader)

            Text("Write it yourself or start with AI.")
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
            QuizStatCard(value: "12", title: "My quizzes")
            QuizStatCard(value: "3", title: "Drafts", valueColor: .appError)
            QuizStatCard(value: "4.8", title: "Avg rating")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Creator tools

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("Creator tools")
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .padding(.top, AppSpacing.large)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                NavigationLink {
                    QuizDetailsView()
                } label: {
                    QuizToolRow(systemImage: "plus",
                                title: "Create Custom Quiz",
                                subtitle: "Write questions manually")
                }
                .buttonStyle(.plain)

                rowDivider

                NavigationLink {
                    MyQuizzesView(quizService: services.quizzes,
                                  ownerId: session.currentUser?.id ?? "")
                } label: {
                    QuizToolRow(systemImage: "book",
                                title: "Manage Your Quizzes",
                                subtitle: "Edit, filter, reorder, or delete")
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
                                title: "Share Your Quiz",
                                subtitle: "Room code and direct link")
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
    CreateQuizHomeView()
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
}
