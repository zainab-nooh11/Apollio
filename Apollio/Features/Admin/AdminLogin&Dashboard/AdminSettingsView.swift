//
//  AdminSettingsView.swift
//  Apollio
//
//  Created by Zahra on 03/12/2026.
//

import SwiftUI

struct AdminSettingsView: View {
    let admin: AdminUser
    let onLogOut: () -> Void

    @State private var isConfirmingLogOut = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("ADMIN")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.brandBlueText)
                    .accessibilityHidden(true)

                Text("Account")
                    .font(.appTitle)
                    .foregroundStyle(Color.appTextPrimary)
                    .padding(.vertical, AppSpacing.small)
                    .accessibilityAddTraits(.isHeader)

                AppCard {
                    HStack(spacing: 12) {
                        Image(systemName: "person")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.brandBlue)
                            .frame(width: 56, height: 56)
                            .background(Color.brandBlue.opacity(0.12), in: .rect(cornerRadius: AppRadius.field))
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(admin.displayName)
                                .font(.appHeadline)
                                .foregroundStyle(Color.appTextPrimary)
                            Text(admin.email)
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextSecondary)
                            Text("Administrator")
                                .font(.appFootnote)
                                .foregroundStyle(Color.brandBlueText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }

                NavigationLink(value: AdminRoute.changePassword) {
                    AppCard {
                        HStack {
                            Text("Change password")
                                .font(.appBody)
                                .foregroundStyle(Color.appTextPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.appFootnote.weight(.semibold))
                                .foregroundStyle(Color.appTextSecondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.small) {
                Button { isConfirmingLogOut = true } label: {
                    DangerLabel(title: "Log out")
                }

                NavigationLink(value: AdminRoute.deleteAccount) {
                    DangerLabel(title: "Delete account")
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar("Settings")
        .confirmationDialog("Log out of the admin panel?", isPresented: $isConfirmingLogOut, titleVisibility: .visible) {
            Button("Log Out", role: .destructive, action: onLogOut)
        }
    }
}

/// Pale red capsule used for Log out / Delete account (Figma: AdminSettings bottom buttons).
private struct DangerLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.appHeadline)
            .foregroundStyle(Color.appError)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appErrorBackground))
    }
}

#Preview("Settings") {
    NavigationStack {
        AdminSettingsView(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            onLogOut: {}
        )
    }
}
