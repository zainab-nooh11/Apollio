//
//  CreateQuizHomeView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Root screen of the Create Quiz tab. Same layout and sizes as the Host
/// Dashboard (header banner, stat tiles, action rows), so the two match.
/// MainTabView already puts each tab in its own NavigationStack, so this screen
/// must not add another one: two stacks inside each other break the back button.
struct CreateQuizHomeView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var viewModel = CreateQuizHomeViewModel()

    // One switch per screen opened from here. Turning a switch off closes that
    // screen and everything opened after it, which is how Done comes back here.
    @State private var showCreator = false
    @State private var showMyQuizzes = false
    @State private var showShare = false
    @State private var showOpenCode = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                toolsSection
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Create Quiz"))
        .toolbarColorScheme(.dark, for: .navigationBar)   // white title over the banner
        .navigationDestination(isPresented: $showCreator) {
            QuizDetailsView()
                .environment(\.backToCreateQuizHome, { goHome() })
        }
        .navigationDestination(isPresented: $showMyQuizzes) {
            MyQuizzesView(quizService: services.quizzes,
                          ownerId: session.currentUser?.id ?? "")
                .environment(\.backToCreateQuizHome, { goHome() })
        }
        .navigationDestination(isPresented: $showShare) {
            // Pick a published quiz, then Share quiz on its summary.
            MyQuizzesView(quizService: services.quizzes,
                          ownerId: session.currentUser?.id ?? "",
                          filter: .published)
                .environment(\.backToCreateQuizHome, { goHome() })
        }
        .navigationDestination(isPresented: $showOpenCode) {
            OpenSharedQuizView(quizService: services.quizzes)
        }
        // Runs every time the screen appears, so the numbers update after you create a quiz.
        .task {
            await viewModel.load(quizService: services.quizzes, ownerId: session.currentUser?.id)
        }
    }

    /// Closes everything opened from this screen and shows it again.
    private func goHome() {
        showCreator = false
        showMyQuizzes = false
        showShare = false
        showOpenCode = false
    }

    // MARK: Header (title + stats), same as the Host Dashboard

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("Create your own quiz"))
                .font(.appLargeTitle)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text(L("Write it yourself or start with AI."))
                .font(.appSubheadline)
                .foregroundStyle(.white.opacity(0.9))
                .padding(.top, 4)
            stats
                .padding(.top, AppSpacing.medium + 4)
        }
        .padding(.horizontal, AppSpacing.large)
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.large)
        .readableContentWidth()
        .appHeaderBanner()
    }

    /// Side by side; stacked at accessibility text sizes so labels never truncate.
    private var stats: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.small + 4))
            : AnyLayout(HStackLayout(spacing: AppSpacing.small + 4))
        return layout {
            QuizStatCard(value: viewModel.text(for: viewModel.totalCount), title: L("My quizzes"))
            QuizStatCard(value: viewModel.text(for: viewModel.draftCount), title: L("Drafts"),
                         valueColor: .statusDraftText)
            QuizStatCard(value: viewModel.text(for: viewModel.publishedCount), title: L("Published"),
                         valueColor: .statusLiveText)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Creator tools, same rows as the Host Dashboard

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: L("Creator tools"))
            AppCard {
                // Same 18pt gap at the card's edges and on both sides of each divider.
                VStack(spacing: AppSpacing.small) {
                    Button { showCreator = true } label: {
                        HostActionRow(systemImage: "plus",
                                      title: L("Create Custom Quiz"),
                                      subtitle: L("Write questions manually"))
                    }
                    Divider().padding(.leading, 56)
                    Button { showMyQuizzes = true } label: {
                        HostActionRow(systemImage: "book",
                                      title: L("Manage Your Quizzes"),
                                      subtitle: L("Edit, filter, duplicate, or delete"))
                    }
                    Divider().padding(.leading, 56)
                    Button { showShare = true } label: {
                        HostActionRow(systemImage: "point.3.connected.trianglepath.dotted",
                                      title: L("Share Your Quiz"),
                                      subtitle: L("Share a quiz with its code"))
                    }
                    Divider().padding(.leading, 56)
                    Button { showOpenCode = true } label: {
                        HostActionRow(systemImage: "text.magnifyingglass",
                                      title: quizText("Open a Shared Quiz", "فتح اختبار مُشارك"),
                                      subtitle: quizText("Use a code a friend sent you", "استخدم رمزًا أرسله لك صديق"))
                    }
                }
                .buttonStyle(.plain)
                .padding(.vertical, -AppSpacing.small)
            }
        }
        .padding(.horizontal, AppSpacing.large)
        .padding(.top, AppSpacing.large)
        .padding(.bottom, AppSpacing.medium)
        .readableContentWidth()
    }
}

#Preview {
    // In the app, MainTabView gives this screen its NavigationStack.
    NavigationStack {
        CreateQuizHomeView()
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
