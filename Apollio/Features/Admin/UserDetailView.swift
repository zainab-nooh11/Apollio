//
//  UserDetailView.swift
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
                    ErrorBanner(message: L("Couldn't load this user. Go back and try again."))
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
        .appNavigationBar(L("User Details"))
        .task { await viewModel.load() }
        // Warning message alert (Figma: WarnUserAlert)
        .alert(L("Warning Message"), isPresented: $viewModel.isShowingWarnAlert) {
            TextField(L("Message"), text: $viewModel.warningMessage)
            Button(L("Cancel"), role: .cancel) { viewModel.cancelWarning() }
            Button(L("Send")) { Task { await viewModel.sendWarning() } }
        } message: {
            Text(L(viewModel.warnError ?? L("Write a warning message for the user")))
        }
        // "Warning sent", "User suspended"...
        .alert(L("Done"), isPresented: Binding(
            get: { viewModel.infoMessage != nil },
            set: { if !$0 { viewModel.infoMessage = nil } }
        )) {
            Button(L("OK")) {}
        } message: {
            Text(L(viewModel.infoMessage ?? ""))
        }
        // Suspend: the player gets a message and can't play or create quizzes until unsuspended.
        .alert(L("Suspend this player?"), isPresented: $viewModel.isShowingSuspendAlert) {
            TextField(L("Reason (optional)"), text: $viewModel.suspendReason)
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Suspend")) { Task { await viewModel.suspend() } }
        } message: {
            Text(L("They get a message. They can't play or create quizzes until you unsuspend them."))
        }
        // Remove: the player gets an email, because the account is gone.
        .alert(L("Remove this account?"), isPresented: $viewModel.isShowingRemoveAlert) {
            TextField(L("Reason (optional)"), text: $viewModel.removeReason)
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Remove Account"), role: .destructive) { Task { await viewModel.removeAccount() } }
        } message: {
            Text(L("The account is removed for good and the player gets an email. This can't be undone."))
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
            Text(masked(user.name))
                .font(.title2.bold())
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(user.email)
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
            AdminStatusText(title: user.displayStatus.title, color: user.displayStatus.color)
                .padding(.top, 2)
        }

        HStack(spacing: AppSpacing.small) {
            AdminStatTile(value: user.level, title: L("Level"))
            AdminStatTile(value: user.challengesMade, title: L("Challenges made"))
            AdminStatTile(value: user.reports, title: L("Reports"))
        }
        .fixedSize(horizontal: false, vertical: true)

        AdminSectionTitle(L("Account overview"))
            .padding(.top, AppSpacing.small)

        AdminListCard {
            InfoRow(title: L("Username"), value: masked("@\(user.username)"))
            AdminRowDivider()
            InfoRow(title: L("Joined"), value: user.joined.formatted(.dateTime.day().month(.abbreviated).year()))
        }

        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: L("Warn User")) { viewModel.beginWarning() }

            if user.status == .suspended {
                SecondaryButton(title: L("Unsuspend User")) {
                    Task { await viewModel.unsuspend() }
                }
            } else {
                SecondaryButton(title: L("Suspend User")) {
                    viewModel.beginSuspend()
                }
            }

            AdminDangerButton(title: L("Remove Account"), isLoading: viewModel.isWorking) {
                viewModel.beginRemove()
            }
        }
    }
}

private struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(L(title))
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
