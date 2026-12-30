//
//  AdminSettingsView.swift
//  Apollio
//
//  Created by Zahra on 03/12/2026.
//
//  Figma: AdminSettings
//  Team components used: AppCard, ErrorBanner, appScreenBackground, appNavigationBar,
//  readableContentWidth (+ the admin helpers AdminListCard, AdminInfoRow, AdminSectionTitle).
//

import SwiftUI

struct AdminSettingsView: View {
    let admin: AdminUser
    let onLogOut: () -> Void

    @State private var viewModel: AdminSettingsViewModel
    @State private var isConfirmingLogOut = false

    // Small preferences kept on the device.
    @AppStorage(AdminPreferenceKey.notifyNewReports) private var notifyNewReports = true
    @AppStorage(AdminPreferenceKey.wordFilterReports) private var wordFilterReports = true
    // Language, theme and text size are shared with the player side (see AppAppearance.swift).
    @Bindable private var localizer = Localizer.shared
    @AppStorage(AppPreferenceKey.theme) private var theme: AppThemeChoice = .system
    @AppStorage(AppPreferenceKey.textSize) private var textSize: AppTextSizeChoice = .standard

    init(admin: AdminUser, viewModel: AdminSettingsViewModel, onLogOut: @escaping () -> Void) {
        self.admin = admin
        self.onLogOut = onLogOut
        _viewModel = State(initialValue: viewModel)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(L("ADMIN"))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.brandBlueText)
                    .accessibilityHidden(true)

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load your profile. Pull down to try again."))
                }

                accountSection
                notificationsSection
                moderationSection
                appSection
                supportSection
                accountButtons
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .refreshable { await viewModel.load() }
        .appScreenBackground()
        .appNavigationBar(L("Settings"))
        .task { await viewModel.load() }
        .confirmationDialog(L("Log out of the admin panel?"), isPresented: $isConfirmingLogOut, titleVisibility: .visible) {
            Button(L("Log Out"), role: .destructive, action: onLogOut)
        }
    }

    // MARK: Account

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Account"))
                .padding(.top, AppSpacing.small)

            // Profile card → Profile screen
            NavigationLink(value: AdminProfileRoute()) {
                AppCard {
                    HStack(spacing: 12) {
                        AdminAvatarView(data: viewModel.profile?.avatarData, size: 56)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(viewModel.profile?.fullName ?? admin.displayName)
                                .font(.appHeadline)
                                .foregroundStyle(Color.appTextPrimary)
                            Text(viewModel.profile?.email ?? admin.email)
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextSecondary)
                            Text(L("Administrator"))
                                .font(.appFootnote)
                                .foregroundStyle(Color.brandBlueText)
                        }

                        Spacer(minLength: AppSpacing.small)

                        Image(systemName: "chevron.forward")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Color.appTextSecondary)
                            .accessibilityHidden(true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .buttonStyle(.plain)

            // Email (read only: it is the login email)
            AppCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Email"))
                        .font(.appSubheadline.weight(.medium))
                        .foregroundStyle(Color.appTextPrimary)
                    Text(viewModel.profile?.email ?? admin.email)
                        .font(.appBody)
                        .foregroundStyle(Color.appTextPrimary)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                }
                .accessibilityElement(children: .combine)
            }

            NavigationLink(value: AdminRoute.changeEmail) {
                AppCard {
                    HStack {
                        Text(L("Change email"))
                            .font(.appBody)
                            .foregroundStyle(Color.appTextPrimary)
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Color.appTextSecondary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)

            NavigationLink(value: AdminRoute.changePassword) {
                AppCard {
                    HStack {
                        Text(L("Change password"))
                            .font(.appBody)
                            .foregroundStyle(Color.appTextPrimary)
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Color.appTextSecondary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Notifications

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Notifications"))
                .padding(.top, AppSpacing.small)

            AdminListCard {
                AdminToggleRow(
                    title: L("New reports"),
                    subtitle: L("Alert when something is reported"),
                    isOn: $notifyNewReports
                )
                .onChange(of: notifyNewReports) { _, isOn in
                    // The first time it is switched on, iOS asks the admin to allow notifications.
                    if isOn { NewReportNotifier.shared.askForPermission() }
                }
            }
        }
    }

    // MARK: Moderation

    private var moderationSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Moderation"))
                .padding(.top, AppSpacing.small)

            AdminListCard {
                NavigationLink(value: BadWordsRoute()) {
                    AdminInfoRow(title: L("Bad words list"), value: viewModel.badWordsText, showsChevron: true)
                }
                .buttonStyle(.plain)

                AdminRowDivider()

                AdminToggleRow(
                    title: L("Let the word filter report offensive words"),
                    subtitle: L("It files reports like a player"),
                    isOn: $wordFilterReports
                )
            }
        }
    }

    // MARK: App (language + theme)

    private var appSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("App"))
                .padding(.top, AppSpacing.small)

            AdminListCard {
                Menu {
                    Picker(L("Language"), selection: $localizer.language) {
                        ForEach(AppLanguage.allCases) { choice in
                            Text(L(choice.title)).tag(choice)
                        }
                    }
                } label: {
                    AdminInfoRow(title: L("Language"), value: localizer.language.title, showsChevron: true)
                }

                AdminRowDivider()

                Menu {
                    Picker(L("Theme"), selection: $theme) {
                        ForEach(AppThemeChoice.allCases) { choice in
                            Text(L(choice.title)).tag(choice)
                        }
                    }
                } label: {
                    AdminInfoRow(title: L("Theme"), value: L(theme.title), showsChevron: true)
                }

                AdminRowDivider()

                Menu {
                    Picker(L("Text size"), selection: $textSize) {
                        ForEach(AppTextSizeChoice.allCases) { choice in
                            Text(L(choice.title)).tag(choice)
                        }
                    }
                } label: {
                    AdminInfoRow(title: L("Text size"), value: L(textSize.title), showsChevron: true)
                }
            }
        }
    }

    // MARK: Support

    private var supportSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Support"))
                .padding(.top, AppSpacing.small)

            AdminListCard {
                NavigationLink(value: ReportProblemRoute()) {
                    AdminInfoRow(title: L("Report a problem"), showsChevron: true)
                }
                .buttonStyle(.plain)

                AdminRowDivider()

                AdminInfoRow(title: L("About"), value: "\(L("Version")) \(appVersion)")
            }
        }
    }

    // MARK: Log out + delete

    private var accountButtons: some View {
        VStack(spacing: AppSpacing.small) {
            Button { isConfirmingLogOut = true } label: {
                AdminDangerLabel(title: L("Log out"))
            }

            NavigationLink(value: AdminRoute.deleteAccount) {
                AdminDangerLabel(title: L("Delete account"))
            }
        }
        .buttonStyle(.plain)
        .padding(.top, AppSpacing.medium)
    }
}

// MARK: - Pieces

#Preview("Settings") {
    NavigationStack {
        AdminSettingsView(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            viewModel: .init(service: MockAdminSettingsService()),
            onLogOut: {}
        )
    }
}

#Preview("Settings – Dark") {
    NavigationStack {
        AdminSettingsView(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            viewModel: .init(service: MockAdminSettingsService()),
            onLogOut: {}
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Settings – Arabic") {
    NavigationStack {
        AdminSettingsView(
            admin: AdminUser(id: "1", displayName: "Admin", email: "admin@apollio.com"),
            viewModel: .init(service: MockAdminSettingsService()),
            onLogOut: {}
        )
    }
    .onAppear { Localizer.shared.language = .arabic }
    .appAppearance()
}
