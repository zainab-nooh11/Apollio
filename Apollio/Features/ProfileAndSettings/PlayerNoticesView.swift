//
//  PlayerNoticesView.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//
//  The player's "Messages" screen: warnings, "your account was suspended" and
//  "your account is active again" from the admins. (No Figma frame yet: it follows the app's style.)
//
//  Open it from the player side, for example from a bell icon on Home:
//
//      NavigationLink {
//          PlayerNoticesView(viewModel: PlayerNoticesViewModel(userID: userID, service: MockAdminContentService.shared))
//      } label: { ... }
//

import SwiftUI

struct PlayerNoticesView: View {
    @State private var viewModel: PlayerNoticesViewModel

    init(viewModel: PlayerNoticesViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: "PLAYER",
                    title: "Messages",
                    subtitle: "Messages from the Apollio admins."
                )

                if viewModel.loadFailed {
                    ErrorBanner(message: "Couldn't load your messages. Pull down to try again.")
                }

                if viewModel.isLoading {
                    ProgressView().padding(.top, AppSpacing.extraLarge)
                } else if viewModel.notices.isEmpty {
                    EmptyStateView(
                        systemImage: "bell",
                        title: "No messages yet",
                        message: "When an admin writes to you, it shows up here."
                    )
                } else {
                    AdminListCard {
                        ForEach(viewModel.notices) { notice in
                            if notice.id != viewModel.notices.first?.id {
                                AdminRowDivider()
                            }
                            Button {
                                Task { await viewModel.markRead(notice) }
                            } label: {
                                NoticeRow(notice: notice)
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
        .appScreenBackground()
        .appNavigationBar("Messages")
        .task { await viewModel.load() }
    }
}

private struct NoticeRow: View {
    let notice: UserNotice

    private var symbol: String {
        switch notice.kind {
        case .warning:        "exclamationmark.triangle"
        case .suspended:      "pause.circle"
        case .unsuspended:    "checkmark.circle"
        case .accountRemoved: "person.crop.circle.badge.xmark"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AdminIconTile(systemImage: symbol)

            VStack(alignment: .leading, spacing: 4) {
                Text(notice.title)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
                Text(notice.message)
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
                Text(notice.date.formatted(.dateTime.day().month(.abbreviated).hour().minute()))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }

            Spacer(minLength: AppSpacing.small)

            if !notice.isRead {
                Circle()
                    .fill(Color.appPrimaryButton)
                    .frame(width: 10, height: 10)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(AppSpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(notice.isRead ? "" : "Unread")
    }
}

#Preview("Messages") {
    NavigationStack {
        PlayerNoticesView(
            viewModel: .init(userID: "player-001", service: MockAdminContentService.shared)
        )
    }
}
