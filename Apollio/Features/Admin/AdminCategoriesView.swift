//
//  AdminCategoriesView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

struct AdminCategoriesView: View {
    @State private var viewModel: AdminCategoriesViewModel

    init(viewModel: AdminCategoriesViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: L("ADMIN"), title: L("View Categories"))

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load the categories. Pull down to try again."))
                }

                if viewModel.isLoading {
                    ProgressView()
                        .padding(.top, AppSpacing.extraLarge)
                } else if viewModel.categories.isEmpty {
                    EmptyStateView(
                        systemImage: "tray",
                        title: L("No categories yet"),
                        message: L("Add the first category for quiz creators.")
                    )
                } else {
                    AdminListCard {
                        ForEach(viewModel.categories) { category in
                            if category.id != viewModel.categories.first?.id {
                                AdminRowDivider()
                            }
                            NavigationLink(value: CategoryFormRoute(categoryID: category.id)) {
                                CategoryRow(category: category)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .refreshable { await viewModel.load() }
        .safeAreaInset(edge: .bottom) {
            NavigationLink(value: CategoryFormRoute(categoryID: nil)) {
                AdminPrimaryLabel(title: L("Add Category"))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Categories"))
        .task { await viewModel.load() }
    }
}

private struct CategoryRow: View {
    let category: ManagedCategory

    var body: some View {
        HStack(spacing: 12) {
            AdminIconTile(systemImage: "tray.full")

            VStack(alignment: .leading, spacing: 2) {
                Text(category.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
                Text(L(category.usageText))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: AppSpacing.small)

            Text(L("Edit"))
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)

            Image(systemName: "chevron.right")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint(L("Edit this category"))
    }
}

#Preview("Categories") {
    NavigationStack {
        AdminCategoriesView(viewModel: .init(service: MockAdminContentService()))
    }
}

#Preview("Categories – Dark") {
    NavigationStack {
        AdminCategoriesView(viewModel: .init(service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
