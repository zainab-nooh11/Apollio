//
//  WarningMessagesRow.swift
//  Apollio
//
//  Created by Zahra on 30/12/2026.
//
//  The "Warning Messages from Admin" button on the player's profile.
//  - Gray and not clickable while the player has no warnings.
//  - A glass bubble shows how many warnings are new (the same bubble as the Reports row on the
//    admin dashboard). Warnings that were read stay in the list but don't count.
//  - Checks for new warnings every few seconds while the profile is open.
//
//  Put it in ProfileView:   WarningMessagesRow()
//

import SwiftUI

struct WarningMessagesRow: View {
    @Environment(SessionManager.self) private var session

    var body: some View {
        if let user = session.currentUser {
            WarningMessagesButton(userID: user.id)
                .id(user.id)
        }
    }
}

private struct WarningMessagesButton: View {
    @State private var viewModel: PlayerNoticesViewModel

    init(userID: String) {
        _viewModel = State(initialValue: PlayerNoticesViewModel(
            userID: userID,
            service: PlayerNoticeServiceFactory.make(userID: userID)
        ))
    }

    private var hasWarnings: Bool { !viewModel.notices.isEmpty }

    private var subtitle: String {
        if !hasWarnings { return L("No warnings yet") }
        if viewModel.unreadCount > 0 { return L("You have new messages") }
        return L("Tap to read your messages")
    }

    var body: some View {
        NavigationLink {
            PlayerNoticesView(viewModel: viewModel)
        } label: {
            AppCard {
                HStack(spacing: AppSpacing.small + 4) {
                    Image(systemName: "exclamationmark.bubble")
                        .font(.title3)
                        .foregroundStyle(Color.brandGold)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Warning Messages from Admin"))
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L(subtitle))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }

                    Spacer(minLength: AppSpacing.small)

                    if viewModel.unreadCount > 0 {
                        Text(viewModel.unreadCount.formatted())
                            .font(.appSubheadline.weight(.medium))
                            .foregroundStyle(Color.appTextPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .glassEffect(.regular, in: .capsule)
                            .accessibilityHidden(true)
                    }

                    Image(systemName: "chevron.right")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .disabled(!hasWarnings)
        .opacity(hasWarnings ? 1 : 0.5)
        .accessibilityElement(children: .combine)
        .accessibilityValue(viewModel.unreadCount > 0 ? "\(viewModel.unreadCount) \(L("New"))" : "")
        .task {
            // Looks for new warnings while the profile is on screen.
            while !Task.isCancelled {
                await viewModel.load()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
}

#Preview("Warning button") {
    NavigationStack {
        WarningMessagesRow()
            .padding()
    }
    .environment(SessionManager.preview)
}
