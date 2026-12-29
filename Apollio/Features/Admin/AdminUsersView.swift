//
//  AdminUsersView.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

struct AdminUsersView: View {
    @State private var viewModel: AdminUsersViewModel

    init(viewModel: AdminUsersViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: L("ADMIN"), title: L("Search Users"))

                AppSearchBar(text: $viewModel.searchText, placeholder: L("Search by name or email"))

                Picker(L("Show"), selection: $viewModel.filter) {
                    ForEach(UserFilter.allCases) { filter in
                        Text(L(filter.title)).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load the users. Pull down to try again."))
                }

                if viewModel.isLoading {
                    ProgressView()
                        .padding(.top, AppSpacing.extraLarge)
                } else if viewModel.visibleUsers.isEmpty {
                    EmptyStateView(
                        systemImage: "person.crop.circle.badge.questionmark",
                        title: L("No users found"),
                        message: L("Try a different search or filter.")
                    )
                } else {
                    AdminListCard {
                        ForEach(viewModel.visibleUsers) { user in
                            if user.id != viewModel.visibleUsers.first?.id {
                                AdminRowDivider()
                            }
                            NavigationLink(value: UserDetailRoute(userID: user.id)) {
                                UserRow(user: user)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(L("Tap a user to view details"))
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
        .appNavigationBar(L("Users"))
        .task { await viewModel.load() }
    }
}

private struct UserRow: View {
    let user: ManagedUser

    var body: some View {
        HStack(spacing: 12) {
            AdminIconTile(systemImage: "person")

            VStack(alignment: .leading, spacing: 2) {
                Text(masked(user.name))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                Text(masked("@\(user.username)"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
            }

            Spacer(minLength: AppSpacing.small)

            AdminStatusText(title: user.displayStatus.title, color: user.displayStatus.color)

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

#Preview("Users") {
    NavigationStack {
        AdminUsersView(viewModel: .init(service: MockAdminContentService()))
    }
}

#Preview("Users – Dark") {
    NavigationStack {
        AdminUsersView(viewModel: .init(service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
