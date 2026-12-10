//
//  UserDetailsView.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

struct UserDetailView: View {
    @State private var viewModel: UserDetailViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: UserDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                if let user = viewModel.user {
                    profile(for: user)
                } else if viewModel.loadFailed {
                    ErrorBanner(message: "Couldn't load this user. Go back and try again.")
                } else {
                    ProgressView().padding(.top, AppSpacing.extraLarge)
                }

                if let actionError = viewModel.actionError {
                    ErrorBanner(message: actionError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar("User Details")
        .task { await viewModel.load() }
        // Warning message alert (Figma: WarnUserAlert)
        .alert("Warning Message", isPresented: $viewModel.isShowingWarnAlert) {
            TextField("Message", text: $viewModel.warningMessage)
            Button("Cancel", role: .cancel) { viewModel.cancelWarning() }
            Button("Send") { Task { await viewModel.sendWarning() } }
        } message: {
            Text(viewModel.warnError ?? "Write a warning message for the user")
        }
        // "Warning sent", "User suspended"...
        .alert("Done", isPresented: Binding(
            get: { viewModel.infoMessage != nil },
            set: { if !$0 { viewModel.infoMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(viewModel.infoMessage ?? "")
        }
        .confirmationDialog("Remove this account?", isPresented: $viewModel.isConfirmingRemove, titleVisibility: .visible) {
            Button("Remove Account", role: .destructive) {
                Task { await viewModel.removeAccount() }
            }
        } message: {
            Text("The user's account is permanently removed. This can't be undone.")
        }
        .onChange(of: viewModel.didRemove) { _, removed in
            if removed { dismiss() }
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func profile(for user: ManagedUser) -> some View {
        AdminIconTile(systemImage: "person", size: 100)
            .padding(.top, AppSpacing.small)

        VStack(spacing: 4) {
            Text(user.name)
                .font(.title2.bold())
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(user.email)
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
        }

        HStack(spacing: AppSpacing.small) {
            AdminStatTile(value: user.level, title: "Level")
            AdminStatTile(value: user.challengesMade, title: "Challenges made")
            AdminStatTile(value: user.reports, title: "Reports")
        }
        .fixedSize(horizontal: false, vertical: true)

        AdminSectionTitle("Account overview")
            .padding(.top, AppSpacing.small)

        AdminListCard {
            InfoRow(title: "Username", value: "@\(user.username)")
            AdminRowDivider()
            InfoRow(title: "Joined", value: user.joined.formatted(.dateTime.day().month(.abbreviated).year()))
        }

        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: "Warn User") { viewModel.beginWarning() }

            SecondaryButton(title: user.status == .suspended ? "Unsuspend User" : "Suspend User") {
                Task { await viewModel.toggleSuspension() }
            }

            AdminDangerButton(title: "Remove Account", isLoading: viewModel.isWorking) {
                viewModel.isConfirmingRemove = true
            }
        }
    }
}

private struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.appBody)
                .foregroundStyle(Color.appTextPrimary)
            Spacer()
            Text(value)
                .font(.appBody)
                .foregroundStyle(Color.appTextSecondary)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.medium)
        .accessibilityElement(children: .combine)
    }
}

#Preview("User detail") {
    NavigationStack {
        UserDetailView(viewModel: .init(userID: "u3", service: MockAdminContentService()))
    }
}

#Preview("User detail – Dark") {
    NavigationStack {
        UserDetailView(viewModel: .init(userID: "u3", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
