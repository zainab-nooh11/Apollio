//
//  AdminDashboardView.swift
//  Apollio
//
//  Created by Zahra
//

import SwiftUI

struct AdminDashboardView: View {
    @State private var viewModel: AdminDashboardViewModel
    @State private var path: [AdminRoute] = []
    @State private var isConfirmingSignOut = false

    private let onSignOut: () -> Void

    init(viewModel: AdminDashboardViewModel, onSignOut: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onSignOut = onSignOut
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    manageSection
                }
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .background { AppBackground() }
            .navigationTitle("Dashboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { path.append(.settings) } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isConfirmingSignOut = true } label: {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                    }
                    .accessibilityLabel("Log out")
                }
            }
            .navigationDestination(for: AdminRoute.self) { route in
                AdminPlaceholderView(route: route)
            }
            .confirmationDialog(
                "Log out of the admin panel?",
                isPresented: $isConfirmingSignOut,
                titleVisibility: .visible
            ) {
                Button("Log Out", role: .destructive, action: onSignOut)
            }
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
        }
    }

    // MARK: Header (greeting + stats)

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("ADMIN")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .accessibilityHidden(true)

            Text(viewModel.greeting)
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)

            Text(viewModel.dateText)
                .font(.footnote)
                .foregroundStyle(.white)
                .padding(.top, 4)

            statsRow
                .padding(.top, 28)
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .padding(.bottom, 13)
        .readableWidth()
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36, style: .continuous)
                .fill(LinearGradient(
                    colors: [Theme.headerTop, Theme.headerBottom],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .ignoresSafeArea(edges: .top)
        }
    }

    private var statsRow: some View {
        let stats = viewModel.stats ?? .placeholder

        return HStack(spacing: 8) {
            DashboardStatCard(value: stats.users, title: "Users")
            DashboardStatCard(value: stats.openReports, title: "Open reports")
            DashboardStatCard(value: stats.liveChallenges, title: "Live challenges")
        }
        .redacted(reason: viewModel.stats == nil ? .placeholder : [])
    }

    // MARK: "Manage Apollio" list

    private var manageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Manage Apollio")
                .font(.title3.bold())
                .padding(.top, 22)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(AdminRoute.manageable, id: \.self) { route in
                    if route != AdminRoute.manageable.first {
                        Rectangle()
                            .fill(Theme.separator)
                            .frame(height: 0.5)
                            .padding(.horizontal, 16)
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
            .cardStyle()

            if viewModel.loadFailed {
                Text("Couldn't load the latest numbers. Pull down to try again.")
                    .font(.footnote)
                    .foregroundStyle(Theme.error)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 32)
        .readableWidth()
    }
}

// MARK: - Subviews

private struct DashboardStatCard: View {
    let value: Int
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value.formatted())
                .font(.title.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(title)
                .font(.footnote.weight(.medium))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.primary)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 87, alignment: .topLeading)
        .cardStyle(cornerRadius: 20, shadowRadius: 8)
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
                .foregroundStyle(Theme.accent)
                .frame(width: 48, height: 48)
                .background(Theme.iconTile, in: .rect(cornerRadius: 16))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(route.title)
                    .font(.body)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if let badge {
                Text(badge.formatted())
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .accessibilityHidden(true)
            }

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.chevron)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Stand-in for the screens we haven't built yet (Users, Quizzes, Reports, ...).
struct AdminPlaceholderView: View {
    let route: AdminRoute

    var body: some View {
        ContentUnavailableView(
            route.title,
            systemImage: route.systemImage,
            description: Text("This screen will be built next.")
        )
        .background { AppBackground() }
        .navigationTitle(route.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Dashboard") {
    AdminDashboardView(
        viewModel: .init(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            statsService: MockAdminStatsService()
        ),
        onSignOut: {}
    )
}

#Preview("Dashboard – Dark") {
    AdminDashboardView(
        viewModel: .init(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            statsService: MockAdminStatsService()
        ),
        onSignOut: {}
    )
    .preferredColorScheme(.dark)
}

