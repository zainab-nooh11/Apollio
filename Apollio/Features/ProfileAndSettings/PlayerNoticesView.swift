//
//  PlayerNoticesView.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//
//  "Warning Messages from Admin": every warning an admin sent to the player, newest first.
//  Messages that are already read stay in the list, in gray. New ones have a blue dot while the
//  player reads them. (No Figma frame: it follows the style of the rest of the app.)
//
//  Opened from the "Warning Messages from Admin" button on the profile (see WarningMessagesRow).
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
                    eyebrow: L("PLAYER"),
                    title: L("Warning Messages from Admin"),
                    subtitle: L("Messages from the Apollio admins.")
                )

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load your messages. Pull down to try again."))
                }

                if viewModel.isLoading {
                    ProgressView().padding(.top, AppSpacing.extraLarge)
                } else if viewModel.notices.isEmpty {
                    EmptyStateView(
                        systemImage: "bell",
                        title: L("No messages yet"),
                        message: L("When an admin writes to you, it shows up here.")
                    )
                } else {
                    ForEach(viewModel.notices) { notice in
                        NoticeCard(notice: notice, isNew: viewModel.isNew(notice))
                    }
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .refreshable { await viewModel.load() }
        .appScreenBackground()
        .appNavigationBar(L("Warning Messages"))
        .task {
            await viewModel.load()
            viewModel.beginViewing()
        }
        // Leaving the screen = the player has seen them.
        .onDisappear { Task { await viewModel.markAllSeen() } }
    }
}

private struct NoticeCard: View {
    let notice: UserNotice
    let isNew: Bool

    /// A message about the player's quiz or challenge (from the "Notify the creator" switch),
    /// not a warning. These have their own label and icon.
    private var isAdminMessage: Bool { notice.id.hasPrefix("admin-note-") }

    private var titleText: String {
        isAdminMessage ? L("A message from the admins") : L(notice.title)
    }

    /// "Your “Quiz name” has been changed or removed by the admins." in the chosen language.
    private var messageText: String {
        guard isAdminMessage,
              let start = notice.message.firstIndex(of: "“"),
              let end = notice.message.lastIndex(of: "”"), start < end else { return notice.message }
        let name = String(notice.message[notice.message.index(after: start)..<end])
        return String(format: L("Your “%@” has been changed or removed by the admins."), name)
    }

    var body: some View {
        AppCard {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isAdminMessage ? "megaphone" : "exclamationmark.triangle")
                    .font(.system(size: 20))
                    .foregroundStyle(isNew ? Color.appPrimaryButton : Color.appTextSecondary)
                    .frame(width: 44, height: 44)
                    .background(
                        isNew ? Color.brandBlue.opacity(0.12) : Color.appFieldFill,
                        in: .rect(cornerRadius: AppRadius.field)
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    // The small label ("A warning from the admins")
                    Text(L(titleText))
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                        .multilineTextAlignment(.leading)
                    // The message itself is the important part, so it is the biggest text
                    Text(L(messageText))
                        .font(.appBody)
                        .foregroundStyle(isNew ? Color.appTextPrimary : Color.appTextSecondary)
                        .multilineTextAlignment(.leading)
                    Text(notice.date.formatted(
                        .dateTime.day().month(.abbreviated).year().hour().minute()
                            .locale(Localizer.shared.language.locale)
                    ))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                }

                Spacer(minLength: AppSpacing.small)

                if isNew {
                    Circle()
                        .fill(Color.appPrimaryButton)
                        .frame(width: 10, height: 10)
                        .padding(.top, 6)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityValue(isNew ? L("New") : L("Read"))
        }
    }
}

#Preview("Warning messages") {
    NavigationStack {
        PlayerNoticesView(
            viewModel: .init(userID: "player-001", service: MockAdminContentService.shared)
        )
    }
}
