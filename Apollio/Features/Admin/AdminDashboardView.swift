//
//  AdminDashboardView.swift
//  Apollio
//
//  Created by Zahra on 01/12/2026.
//

import SwiftUI

struct AdminDashboardView: View {
    @State private var viewModel: AdminDashboardViewModel
    @State private var path = NavigationPath()
    @State private var isConfirmingSignOut = false

    private let authService: any AdminAuthService
    private let contentService: any AdminContentService
    private let settingsService: any AdminSettingsService
    private let onSignOut: () -> Void
    private let onAccountDeleted: () -> Void

    init(
        viewModel: AdminDashboardViewModel,
        authService: any AdminAuthService,
        contentService: any AdminContentService,
        settingsService: any AdminSettingsService,
        onSignOut: @escaping () -> Void,
        onAccountDeleted: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.authService = authService
        self.contentService = contentService
        self.settingsService = settingsService
        self.onSignOut = onSignOut
        self.onAccountDeleted = onAccountDeleted
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    manageSection
                }
            }
            .scrollEdgeEffectHidden(true, for: .top)
            .appScreenBackground()
            .appNavigationBar(L("Dashboard"))
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ToolbarIconButton(systemImage: "gearshape", label: "Settings") {
                        path.append(AdminRoute.settings)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ToolbarIconButton(systemImage: "rectangle.portrait.and.arrow.right", label: "Log out") {
                        isConfirmingSignOut = true
                    }
                }
            }
            .navigationDestination(for: AdminRoute.self) { route in
                destination(for: route)
            }
            .navigationDestination(for: UserDetailRoute.self) { route in
                UserDetailView(viewModel: UserDetailViewModel(userID: route.userID, service: contentService))
            }
            .navigationDestination(for: QuizDetailRoute.self) { route in
                QuizDetailView(viewModel: QuizDetailViewModel(quizID: route.quizID, service: contentService))
            }
            .navigationDestination(for: ReviewQuestionRoute.self) { route in
                ReviewQuestionView(
                    viewModel: ReviewQuestionViewModel(quizID: route.quizID, questionID: route.questionID, service: contentService)
                )
            }
            .navigationDestination(for: AdminProfileRoute.self) { _ in
                AdminProfileView(viewModel: AdminProfileViewModel(service: settingsService))
            }
            .navigationDestination(for: BadWordsRoute.self) { _ in
                BadWordsView(viewModel: BadWordsViewModel(service: settingsService))
            }
            .navigationDestination(for: ReportProblemRoute.self) { _ in
                ReportProblemView(
                    viewModel: ReportProblemViewModel(fromEmail: viewModel.admin.email, service: settingsService)
                )
            }
            .navigationDestination(for: ReviewReportRoute.self) { route in
                ReviewReportView(viewModel: ReviewReportViewModel(reportID: route.reportID, service: contentService))
            }
            .navigationDestination(for: ChallengeDetailRoute.self) { route in
                ChallengeDetailView(viewModel: ChallengeDetailViewModel(challengeID: route.challengeID, service: contentService))
            }
            .navigationDestination(for: CategoryFormRoute.self) { route in
                CategoryFormView(viewModel: CategoryFormViewModel(categoryID: route.categoryID, service: contentService))
            }
            .navigationDestination(for: QuestionFormRoute.self) { route in
                QuestionFormView(
                    viewModel: QuestionFormViewModel(quizID: route.quizID, questionID: route.questionID, service: contentService)
                )
            }
            .confirmationDialog(
                "Log out of the admin panel?",
                isPresented: $isConfirmingSignOut,
                titleVisibility: .visible
            ) {
                Button(L("Log Out"), role: .destructive, action: onSignOut)
            }
            .refreshable { await refresh() }
            .task { await keepRefreshing() }
        }
    }

    /// Keeps the numbers up to date while the dashboard is on screen: a new player, a new report or a
    /// challenge going live shows within a few seconds. It stops when you leave the dashboard
    /// (the task is cancelled) and starts again when you come back.
    private func keepRefreshing() async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: .seconds(5))
        }
    }

    /// Loads the dashboard numbers. "Open reports" is the real number of reports that are not
    /// resolved yet, so it goes down when a report is resolved and up when a new one comes.
    private func refresh() async {
        let openReports = try? await contentService.openReportCount()
        let users = try? await contentService.playerCount()
        let liveChallenges = try? await contentService.liveChallengeCount()
        await viewModel.load(openReports: openReports, users: users, liveChallenges: liveChallenges)
    }

    // MARK: Where each route goes

    @ViewBuilder
    private func destination(for route: AdminRoute) -> some View {
        switch route {
        case .users:
            AdminUsersView(viewModel: AdminUsersViewModel(service: contentService))
        case .quizzes:
            AdminQuizzesView(viewModel: AdminQuizzesViewModel(service: contentService))
        case .reports:
            AdminReportsView(viewModel: AdminReportsViewModel(service: contentService))
        case .categories:
            AdminCategoriesView(viewModel: AdminCategoriesViewModel(service: contentService))
        case .challenges:
            AdminChallengesView(viewModel: AdminChallengesViewModel(service: contentService))
        case .settings:
            AdminSettingsView(
                admin: viewModel.admin,
                viewModel: AdminSettingsViewModel(service: settingsService),
                onLogOut: onSignOut
            )
        case .changePassword:
            ChangePasswordView(
                viewModel: ChangePasswordViewModel(authService: authService),
                onForgotPassword: { path.append(AdminRoute.forgotPassword) }
            )
        case .changeEmail:
            ChangeEmailView(
                viewModel: ChangeEmailViewModel(service: EmailChangeServiceFactory.make(), currentEmail: viewModel.admin.email)
            )
        case .deleteAccount:
            DeleteAccountView(
                viewModel: DeleteAccountViewModel(authService: authService, onDeleted: onAccountDeleted)
            )
        case .forgotPassword:
            AdminForgotPasswordView(
                email: viewModel.admin.email,
                sendReset: { try await authService.sendPasswordReset(email: $0) }
            )
        }
    }

    // MARK: Header (greeting + stats)

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("ADMIN"))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .accessibilityHidden(true)

            Text(L(viewModel.greeting))
                .font(.appLargeTitle)
                .foregroundStyle(.white)
                .padding(.top, 2)
                .accessibilityAddTraits(.isHeader)

            Text(L(viewModel.dateText))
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
            // The banner shape sticks out 140pt ABOVE the header (negative padding), so it
            // fills the status bar + "Dashboard" title area. Change 140 to taste.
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
        let stats = viewModel.stats ?? .placeholder

        return HStack(spacing: AppSpacing.small) {
            DashboardStatCard(value: stats.users, title: L("Users"))
            DashboardStatCard(value: stats.openReports, title: L("Open reports"))
            DashboardStatCard(value: stats.liveChallenges, title: L("Live challenges"))
        }
        .fixedSize(horizontal: false, vertical: true)   // all three cards get the same height
        .redacted(reason: viewModel.stats == nil ? .placeholder : [])
    }

    // MARK: "Manage Apollio" list

    private var manageSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(L("Manage Apollio"))
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .padding(.top, AppSpacing.large)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(AdminRoute.manageable, id: \.self) { route in
                    if route != AdminRoute.manageable.first {
                        Rectangle()
                            .fill(Color.appBorder)
                            .frame(height: 0.5)
                            .padding(.horizontal, AppSpacing.medium)
                    }

                    NavigationLink(value: route) {
                        DashboardRow(
                            route: route,
                            subtitle: viewModel.subtitle(for: route),
                            badge: viewModel.badge(for: route)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(RoundedRectangle(cornerRadius: AppRadius.card).fill(Color.appSurface))
            .appCardShadow()

            if viewModel.loadFailed {
                ErrorBanner(message: L("Couldn't load the latest numbers. Pull down to try again."))
                    .padding(.top, AppSpacing.small)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.bottom, AppSpacing.extraLarge)
        .readableContentWidth()
    }
}

// MARK: - Subviews

/// Dashboard stat tile: built on AppCard, left-aligned like the Figma design.
/// (The team's StatCard is centered and made for the player stats, so it isn't used here.)
private struct DashboardStatCard: View {
    let value: Int
    let title: String

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(value.formatted())
                    .font(.title.bold())
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(L(title))
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct DashboardRow: View {
    let route: AdminRoute
    let subtitle: String
    var badge: Int?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: route.systemImage)
                .font(.system(size: 20))
                .foregroundStyle(Color.appPrimaryButton)
                .frame(width: 48, height: 48)
                .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.field))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(L(route.title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Text(L(subtitle))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }

            Spacer(minLength: AppSpacing.small)

            if let badge {
                Text(badge.formatted())
                    .font(.appSubheadline.weight(.medium))
                    .foregroundStyle(Color.appTextPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .accessibilityHidden(true)
            }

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

#Preview("Dashboard") {
    AdminDashboardView(
        viewModel: .init(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            statsService: MockAdminStatsService()
        ),
        authService: MockAdminAuthService(),
        contentService: MockAdminContentService(),
        settingsService: MockAdminSettingsService(),
        onSignOut: {},
        onAccountDeleted: {}
    )
}

#Preview("Dashboard – Dark") {
    AdminDashboardView(
        viewModel: .init(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            statsService: MockAdminStatsService()
        ),
        authService: MockAdminAuthService(),
        contentService: MockAdminContentService(),
        settingsService: MockAdminSettingsService(),
        onSignOut: {},
        onAccountDeleted: {}
    )
    .preferredColorScheme(.dark)
}
