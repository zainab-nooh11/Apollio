//
//  PlayerSettingsView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//


import SwiftUI

struct PlayerSettingsView<ChangeEmail: View, ChangePassword: View, ReportProblem: View, DeleteAccount: View>: View {
    /// Shown in the Email field (read only).
    let email: String
    let onLogOut: () -> Void

    private let changeEmail: () -> ChangeEmail
    private let changePassword: () -> ChangePassword
    private let reportProblem: () -> ReportProblem
    private let deleteAccount: () -> DeleteAccount

    @State private var isConfirmingLogOut = false
    @State private var showsNotificationsOff = false
    @Environment(\.openURL) private var openURL

    @AppStorage(PlayerPreferenceKey.soundEffects) private var soundEffects = true
    @AppStorage(PlayerPreferenceKey.streakReminders) private var streakReminders = false
    // Theme and text size are shared with the admin side (see AppAppearance.swift).
    @AppStorage(AppPreferenceKey.theme) private var theme: AppThemeChoice = .system
    @AppStorage(AppPreferenceKey.textSize) private var textSize: AppTextSizeChoice = .standard
    @Bindable private var localizer = Localizer.shared

    init(
        email: String,
        onLogOut: @escaping () -> Void,
        @ViewBuilder changeEmail: @escaping () -> ChangeEmail,
        @ViewBuilder changePassword: @escaping () -> ChangePassword,
        @ViewBuilder reportProblem: @escaping () -> ReportProblem,
        @ViewBuilder deleteAccount: @escaping () -> DeleteAccount
    ) {
        self.email = email
        self.onLogOut = onLogOut
        self.changeEmail = changeEmail
        self.changePassword = changePassword
        self.reportProblem = reportProblem
        self.deleteAccount = deleteAccount
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                accountSection
                soundSection
                notificationSection
                privacySection
                supportSection
                accountButtons
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Settings"))
        .confirmationDialog(L("Log out of Apollio?"), isPresented: $isConfirmingLogOut, titleVisibility: .visible) {
            Button(L("Log Out"), role: .destructive, action: onLogOut)
        }
        // RootView schedules and cancels the reminder. Here: ask iOS for permission when it's turned on.
        .onChange(of: streakReminders) { _, isOn in
            guard isOn else { return }
            Task {
                guard await !StreakReminderService.shared.requestPermission() else { return }
                streakReminders = false
                showsNotificationsOff = true
            }
        }
        .alert(L("Notifications are off"), isPresented: $showsNotificationsOff) {
            Button(L("Open Settings")) {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
            Button(L("Cancel"), role: .cancel) { }
        } message: {
            Text(L("To get streak reminders, allow notifications for Apollio, then turn them on here again."))
        }
    }

    // MARK: Account

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Account"))

            // Email (read only: it is the login email)
            AppCard {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Email"))
                        .font(.appSubheadline.weight(.medium))
                        .foregroundStyle(Color.appTextPrimary)
                    Text(email)
                        .font(.appBody)
                        .foregroundStyle(Color.appTextPrimary)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                }
                .accessibilityElement(children: .combine)
            }

            // Change email (a link is sent to the new address)
            NavigationLink {
                changeEmail()
            } label: {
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

            // The shared Change Password screen
            NavigationLink {
                changePassword()
            } label: {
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

    // MARK: Sound

    private var soundSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Sound"))
                .padding(.top, AppSpacing.small)

            AdminListCard {
                AdminToggleRow(title: L("Sound effects"), subtitle: L("Answers and countdown"), isOn: $soundEffects)
            }
        }
    }

    // MARK: Notification

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            AdminSectionTitle(L("Notification"))
                .padding(.top, AppSpacing.small)

            AdminListCard {
                AdminToggleRow(title: L("Streak reminders"), subtitle: L("Daily nudge to keep your streak"), isOn: $streakReminders)
            }
        }
    }

    // MARK: Privacy & appearance

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(L("Appearance"))
                .font(.appTitle)
                .foregroundStyle(Color.appTextPrimary)
                .padding(.top, AppSpacing.small)
                .accessibilityAddTraits(.isHeader)

            AppCard {
                VStack(spacing: AppSpacing.medium) {
                    PlayerPickerField(title: L("Language"), selection: $localizer.language)
                    PlayerPickerField(title: L("Theme"), selection: $theme)
                    PlayerPickerField(title: L("Text size"), selection: $textSize)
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
                // The shared Report a problem screen
                NavigationLink {
                    reportProblem()
                } label: {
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

            // The shared Delete Account screen
            NavigationLink {
                deleteAccount()
            } label: {
                AdminDangerLabel(title: L("Delete account"))
            }
        }
        .buttonStyle(.plain)
        .padding(.top, AppSpacing.medium)
    }
}

// MARK: - A labelled field that opens a small menu (Figma: Who can invite me / Theme / Text size)

private struct PlayerPickerField<Choice: SettingsChoice>: View {
    let title: String
    @Binding var selection: Choice

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(title))
                .font(.appSubheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)

            Menu {
                Picker(title, selection: $selection) {
                    ForEach(Array(Choice.allCases)) { choice in
                        Text(L(choice.title)).tag(choice)
                    }
                }
            } label: {
                HStack {
                    Text(L(selection.title))
                        .font(.appBody)
                        .foregroundStyle(Color.appTextPrimary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.field)
                        .stroke(Color.appBorder.opacity(0.6), lineWidth: 1)
                )
            }
            .accessibilityLabel(title)
            .accessibilityValue(L(selection.title))
        }
    }
}

// MARK: - Preview (uses the SAME shared screens, only with demo data)

#Preview("Player settings") {
    NavigationStack {
        PlayerSettingsView(
            email: "player@apollio.app",
            onLogOut: {},
            changeEmail: {
                ChangeEmailView(viewModel: .init(service: MockEmailChangeService(), currentEmail: "player@apollio.app"))
            },
            changePassword: {
                ChangePasswordView(viewModel: .init(authService: MockAdminAuthService()))
            },
            reportProblem: {
                ReportProblemView(
                    viewModel: .init(fromEmail: "player@apollio.app", service: MockAdminSettingsService()),
                    eyebrow: L("PLAYER")
                )
            },
            deleteAccount: {
                DeleteAccountView(viewModel: .init(authService: MockAdminAuthService(), onDeleted: {}))
            }
        )
    }
}

#Preview("Player settings – Dark") {
    NavigationStack {
        PlayerSettingsView(
            email: "player@apollio.app",
            onLogOut: {},
            changeEmail: {
                ChangeEmailView(viewModel: .init(service: MockEmailChangeService(), currentEmail: "player@apollio.app"))
            },
            changePassword: {
                ChangePasswordView(viewModel: .init(authService: MockAdminAuthService()))
            },
            reportProblem: {
                ReportProblemView(
                    viewModel: .init(fromEmail: "player@apollio.app", service: MockAdminSettingsService()),
                    eyebrow: L("PLAYER")
                )
            },
            deleteAccount: {
                DeleteAccountView(viewModel: .init(authService: MockAdminAuthService(), onDeleted: {}))
            }
        )
    }
    .preferredColorScheme(.dark)
}
