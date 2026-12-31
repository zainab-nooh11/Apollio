//
//  ProfileView.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import SwiftUI

/// User Profile (Feature 10; Figma: UserProfile; Design Document p.55): picture, name, username,
/// level, streak, XP, statistics, badges and recent plays, with Edit Profile, Settings and Log out.
/// Root of the Profile tab.
struct ProfileView: View {
    @State private var viewModel: ProfileViewModel
    @State private var showsSettings = false
    @State private var editedUser: AppUser?
    @State private var confirmsLogOut = false
    @State private var logOutFailed = false
    @State private var history = PlayHistoryViewModel(limit: 3)
    @State private var showsHistory = false
    @State private var showsRankings = false
    @State private var showsPhotoSheet = false
    @State private var showsPhotoOptions = false
    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(challengeService: any ChallengeService, quizService: any QuizService) {
        _viewModel = State(initialValue: ProfileViewModel(challengeService: challengeService, quizService: quizService))
    }

    var body: some View {
        ScrollView {
            // Empty for a moment while logging out.
            if let user = session.currentUser {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    identityCard(user)
                    statistics(user)

                    if let message = viewModel.errorMessage {
                        ErrorBanner(message: message)
                    }

                    rankingsLink
                    WarningMessagesRow()   // Zahra: Warning Messages from Admin
                    badges(user)
                    recentPlays
                    actions(user)
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.medium)
                .readableContentWidth()
            }
        }
        .refreshable { await load() }
        .appScreenBackground()
        .appNavigationBar(L("Profile"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ToolbarIconButton(systemImage: "gearshape", label: "Settings") { showsSettings = true }
            }
        }
        .navigationDestination(isPresented: $showsSettings) { PlayerSettingsScreen() }   // Zahra (Feature 9)
        .navigationDestination(isPresented: $showsHistory) { PlayHistoryView() }
        .navigationDestination(isPresented: $showsRankings) { RankingsView() }
        .navigationDestination(item: $editedUser) { EditProfileView(user: $0, session: session) }
        .task { await load() }
        .confirmationDialog(L("Log out of Apollio?"), isPresented: $confirmsLogOut, titleVisibility: .visible) {
            Button(L("Log Out"), role: .destructive, action: logOut)
        }
        .sheet(isPresented: $showsPhotoSheet) {
            ChangeProfilePictureSheet { data in savePhoto(data) }   // Zahra's shared sheet
        }
        .alert(L("Couldn't save your picture"), isPresented: Binding(
            get: { viewModel.photoError != nil }, set: { if !$0 { viewModel.photoError = nil } })) {
            Button(L("OK"), role: .cancel) {}
        } message: {
            Text(L(viewModel.photoError ?? ""))
        }
        .alert(L("Couldn't log out"), isPresented: $logOutFailed) {
            Button(L("OK"), role: .cancel) {}
        } message: {
            Text(L("Please try again."))
        }
    }

    // MARK: Sections

    /// Figma: picture with a camera badge, name, "@username · Level 18" and the streak.
    /// XP to the next level is below (assessor's suggestion).
    private func identityCard(_ user: AppUser) -> some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                HStack(alignment: .top, spacing: AppSpacing.medium) {
                    photoButton(user)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user.fullName)
                            .font(.appTitle)
                            .foregroundStyle(Color.appTextPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(L("@\(user.username) · Level \(user.level)"))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                        Label("\(user.currentStreak()) day streak", systemImage: "flame")
                            .font(.appFootnote.weight(.medium))
                            .foregroundStyle(Color.appTextPrimary)
                            .labelStyle(GoldIconLabelStyle())
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .frame(minHeight: 68)   // centred beside the picture
                    Spacer(minLength: 0)
                    editButton(user)
                }
                levelProgress(user)
            }
        }
    }

    private func levelProgress(_ user: AppUser) -> some View {
        VStack(spacing: 6) {
            ProgressView(value: Double(user.xpInLevel), total: Double(PlayerProgress.xpPerLevel))
                .tint(Color.brandGold)
            HStack {
                Text(L("\(user.xp.formatted()) XP"))
                Spacer()
                Text(L("\(user.xpToNextLevel) XP to Level \(user.level + 1)"))
            }
            .font(.appFootnote.monospacedDigit())
            .foregroundStyle(Color.appTextSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(user.xp) XP. \(user.xpToNextLevel) XP to level \(user.level + 1)")
    }

    private func photoButton(_ user: AppUser) -> some View {
        Button {
            if user.photo == nil { showsPhotoSheet = true } else { showsPhotoOptions = true }
        } label: {
            AdminAvatarView(data: user.photo, size: 68)
                .overlay { if viewModel.isSavingPhoto { ProgressView() } }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.brandBlueText)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.appSurface))
                        .overlay(Circle().stroke(Color.appBorder, lineWidth: 1))
                        .offset(x: 6, y: 6)
                }
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSavingPhoto)
        .accessibilityLabel(user.photo == nil ? "Add profile picture" : "Change profile picture")
        .confirmationDialog(L("Profile picture"), isPresented: $showsPhotoOptions) {
            Button(L("Choose New Picture")) { showsPhotoSheet = true }
            Button(L("Remove Picture"), role: .destructive) { savePhoto(nil) }
        }
    }

    /// Figma: one card with three statistics. Stacked at accessibility text sizes.
    private func statistics(_ user: AppUser) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: AppSpacing.medium))
            : AnyLayout(HStackLayout(alignment: .top, spacing: AppSpacing.small))
        return AppCard {
            layout {
                ProfileStatistic(value: user.stats.challengesWon, label: "Challenges won", systemImage: "trophy")
                Divider()
                ProfileStatistic(value: viewModel.challengesCreated, label: "Challenges created", systemImage: "person.2")
                Divider()
                ProfileStatistic(value: viewModel.quizzesCreated, label: "Quizzes created", systemImage: "plus.circle")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Opens the global Rankings.
    private var rankingsLink: some View {
        Button { showsRankings = true } label: {
            AppCard {
                HStack(spacing: AppSpacing.small + 4) {
                    Image(systemName: "chart.bar")
                        .font(.title3)
                        .foregroundStyle(Color.brandGold)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Rankings"))
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L("See the top players by XP"))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                    Spacer(minLength: AppSpacing.small)
                    Image(systemName: "chevron.right")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                }
                .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func badges(_ user: AppUser) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HStack(alignment: .firstTextBaseline) {
                HostSectionTitle(title: L("Badges"))
                Text(L("\(Achievement.earned(by: user).count) of \(Achievement.allCases.count)"))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextSecondary)
                    .fixedSize()
                    .accessibilityLabel("\(Achievement.earned(by: user).count) of \(Achievement.allCases.count) earned")
            }
            AchievementsGrid(user: user)
        }
    }

    private var recentPlays: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HStack(alignment: .firstTextBaseline) {
                HostSectionTitle(title: L("Recent plays"))
                if history.plays?.isEmpty == false {
                    Button(L("See All")) { showsHistory = true }
                        .font(.appSubheadline.weight(.medium))
                        .foregroundStyle(Color.brandBlueText)
                        .fixedSize()
                        .accessibilityHint(L("Opens your challenge history"))
                }
            }
            if let plays = history.plays {
                if plays.isEmpty {
                    AppCard {
                        Text(L("Challenges you finish will appear here."))
                            .font(.appSubheadline)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                } else {
                    PlayRecordCard(plays: plays)
                }
            } else if let message = history.errorMessage {
                ErrorBanner(message: message)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
    }

    /// Small pencil beside the name, so editing is always in reach without scrolling.
    private func editButton(_ user: AppUser) -> some View {
        Button { editedUser = user } label: {
            Image(systemName: "pencil")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.brandBlueText)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.appFieldFill))
                .frame(width: 44, height: 44)   // full-size tap target
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(.top, -6)
        .padding(.trailing, -6)
        .accessibilityLabel(L("Edit Profile"))
        .accessibilityHint(L("Change your name and username"))
    }

    private func actions(_ user: AppUser) -> some View {
        Button { confirmsLogOut = true } label: {
            AdminDangerLabel(title: L("Log out"))
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func load() async {
        guard let id = session.currentUser?.id else { return }
        async let totals: Void = viewModel.load(userId: id)
        if let message = await history.load(session: session, service: services.progress) {
            toastCenter?.show(message)
        }
        await totals
    }

    private func savePhoto(_ data: Data?) {
        Task {
            if await viewModel.savePhoto(data, session: session) {
                toastCenter?.show(data == nil ? "Picture removed" : "Picture updated")
            }
        }
    }

    /// RootView returns to Welcome when the session ends.
    private func logOut() {
        do { try session.signOut() } catch { logOutFailed = true }
    }
}

/// One statistic: icon, number and label. Icon first, so the three line up when a label wraps.
private struct ProfileStatistic: View {
    /// Nil while loading.
    let value: Int?
    let label: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(Color.brandGold)
                .frame(height: 24)
            Text(value.map { $0.formatted() } ?? "–")
                .font(.appTitle.monospacedDigit())
                .foregroundStyle(Color.appTextPrimary)
                .contentTransition(.numericText())
            Text(L(label))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value.map(String.init) ?? "loading")")
    }
}

private struct GoldIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(Color.brandGold)
            configuration.title
        }
    }
}

/// Signs in the demo player, so previews show a profile.
private struct ProfilePreview: View {
    @State private var session = SessionManager.preview

    var body: some View {
        NavigationStack {
            ProfileView(challengeService: MockChallengeService(), quizService: MockQuizService())
        }
        .environment(session)
        .environment(AppServices.preview)
        .environment(ToastCenter())
        .task { try? await session.signIn(email: "player@apollio.com", password: "Player123") }
    }
}

#Preview("Light") { ProfilePreview().preferredColorScheme(.light) }
#Preview("Dark") { ProfilePreview().preferredColorScheme(.dark) }
