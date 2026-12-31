//
//  HomeView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// Home (Figma: HomeScreen; Design Document p.23, Feature 1): greeting, level and streak,
/// quick actions and Recent Plays. Values come from the signed-in user's profile.
struct HomeView: View {
    @Environment(SessionManager.self) private var session
    @Environment(AppServices.self) private var services
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?
    @Environment(HostNavigator.self) private var navigator
    @Environment(\.selectTab) private var selectTab
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var history = PlayHistoryViewModel(limit: 3)

    private var summary: HomeSummary { HomeSummary(user: session.currentUser) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                VStack(alignment: .leading, spacing: AppSpacing.extraLarge) {
                    quickActions
                    recentPlays
                }
                .padding(.horizontal, AppSpacing.medium)
                .padding(.top, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
                .readableContentWidth()
            }
        }
        .scrollEdgeEffectHidden(true, for: .top)
        .appScreenBackground()
        .appNavigationBar(L("Home"))
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { profileButton }
                .sharedBackgroundVisibility(.hidden)
        }
        .refreshable { await load() }
        .task { await load() }
    }

    /// Adds results from finished challenges, then loads the latest plays.
    private func load() async {
        if let message = await history.load(session: session, service: services.progress) {
            toastCenter?.show(message)
        }
    }

    // MARK: Header (Figma: gradient header)

    /// Same layout as the Create Quiz header (Ejlal), so the two dashboards match:
    /// navigation title, large title, subtitle, three cards, and the same blue background.
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("Ready to Play?"))
                .font(.appLargeTitle)
                .foregroundStyle(.white)
                .padding(.top, 2)
                .accessibilityAddTraits(.isHeader)

            Text(L(summary.subtitle))
                .font(.appFootnote)
                .foregroundStyle(.white)
                .padding(.top, 4)

            progress
                .padding(.top, AppSpacing.large)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.top, AppSpacing.small)
        .padding(.bottom, AppSpacing.medium)
        .readableContentWidth()
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36, style: .continuous)
                .fill(LinearGradient(colors: [.brandBlue, Color.brandBlue.opacity(0.7)],
                                     startPoint: .top, endPoint: .bottom))
                .padding(.top, -140)
                // Keeps the top blue when pulling down to refresh.
                .background(alignment: .top) {
                    Color.brandBlue.frame(height: 400).offset(y: -540)
                }
        }
    }

    private var profileButton: some View {
        Button { selectTab(.profile) } label: {
            profileImage
                .frame(width: 36, height: 36)
                .background(Circle().fill(.white.opacity(0.2)))
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Profile"))
    }

    /// The profile picture, or initials when there is none.
    @ViewBuilder
    private var profileImage: some View {
        if let photo = session.currentUser?.photo, let image = UIImage(data: photo) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            Text(summary.initials)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
    }

    /// Level, streak and wins in the same three cards as Create Quiz (stacked at accessibility sizes).
    private var progress: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.small))
            : AnyLayout(HStackLayout(spacing: AppSpacing.small))
        return layout {
            QuizStatCard(value: summary.level.formatted(), title: L("Level"))
            QuizStatCard(value: summary.streak.formatted(), title: L("Day streak"), valueColor: .statusDraftText)
            QuizStatCard(value: summary.wins.formatted(), title: summary.wins == 1 ? L("Win") : L("Wins"),
                         valueColor: .statusLiveText)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Quick actions

    /// Join (the core activity) is a full-width row on top; Host and Create share the row below,
    /// with a small My challenges link under them.
    /// The layout sets the hierarchy, so all three cards share one style. Stacked at accessibility sizes.
    private var quickActions: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: L("What would you like to do?"))

            QuickActionCard(systemImage: "rectangle.and.pencil.and.ellipsis", title: "Join a challenge",
                            subtitle: L("Enter a code or browse public challenges"), style: .row) {
                selectTab(.play)
            }

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: AppSpacing.small + 4))
                : AnyLayout(HStackLayout(spacing: AppSpacing.small + 4))
            layout {
                QuickActionCard(systemImage: "person.2", title: "Host a challenge") {
                    navigator.push(.dashboard)
                }
                QuickActionCard(systemImage: "plus", title: "Create a quiz") {
                    selectTab(.createQuiz)
                }
            }
            .fixedSize(horizontal: false, vertical: true)   // equal heights

            // Secondary link under the cards: straight to the host's drafts, lobbies, live games
            // and results without another full card.
            Button { navigator.push(.myChallenges) } label: {
                HStack(spacing: 6) {
                    Label(L("My challenges"), systemImage: "trophy")
                        .labelIconToTitleSpacing(6)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .font(.appSubheadline.weight(.semibold))
                .foregroundStyle(Color.brandBlueText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, 4)
            .padding(.top, -6)
            .accessibilityHint(L("Your drafts, lobbies, live games and results"))
        }
    }

    // MARK: Recent plays

    /// The latest finished challenges. The full history is in Profile.
    private var recentPlays: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: L("Recent plays"))
            if let plays = history.plays {
                if plays.isEmpty { noPlays } else { PlayRecordCard(plays: plays) }
            } else if let message = history.errorMessage {
                ErrorBanner(message: message)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
    }

    private var noPlays: some View {
        // One card: the empty state is also the way to find a challenge.
        Button { selectTab(.play) } label: {
            AppCard {
                HStack(spacing: AppSpacing.small + 4) {
                    HostIconTile(systemImage: "clock.arrow.circlepath", size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("No plays yet"))
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L("Find a challenge to play. Your scores will appear here."))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(L("Opens Play"))
    }
}

/// Display values for the header, from the signed-in user's profile.
private struct HomeSummary {
    let user: AppUser?

    private var firstName: String? {
        user?.fullName.split(separator: " ").first.map(String.init)
    }

    var subtitle: String {
        (firstName.map { L("Welcome back, \($0)!") } ?? L("Welcome back!")) + L(" Join, host or create.")
    }

    /// "AK" for "Alex Kareem".
    var initials: String {
        let letters = (user?.fullName ?? "").split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    var level: Int { user?.level ?? 1 }
    var streak: Int { user?.currentStreak() ?? 0 }
    var wins: Int { user?.stats.challengesWon ?? 0 }
}

/// Quick action (Figma: Join a challenge / Host a challenge / Create a quiz).
/// Same surface, radius, shadow and icon tile as the app's other cards.
private struct QuickActionCard: View {
    enum Style {
        /// Full width: icon, title and subtitle in a row, with a chevron.
        case row
        /// Half width: icon and title in a row.
        case tile
    }

    let systemImage: String
    let title: String
    var subtitle: String? = nil
    var style: Style = .tile
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AppRadius.field + 4, style: .continuous) }

    var body: some View {
        Button(action: action) {
            Group {
                switch style {
                case .row: row
                case .tile: tile
                }
            }
            .padding(14)
            .background(shape.fill(Color.appSurface))
            .appCardShadow()
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    private var titleText: some View {
        Text(L(title))
            .font(.appHeadline)
            .foregroundStyle(Color.appTextPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var row: some View {
        HStack(spacing: AppSpacing.small + 4) {
            if !dynamicTypeSize.isAccessibilitySize {
                HostIconTile(systemImage: systemImage, size: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                titleText
                if let subtitle {
                    Text(L(subtitle))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Icon beside the title, so the card is only as tall as its content.
    private var tile: some View {
        HStack(spacing: AppSpacing.small + 4) {
            if !dynamicTypeSize.isAccessibilitySize {
                HostIconTile(systemImage: systemImage, size: 38)
            }
            titleText
            Spacer(minLength: 0)
        }
        // Fills the row, so both tiles have equal heights.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

#Preview("Light") {
    NavigationStack { HomeView() }
        .environment(HostNavigator())
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { HomeView() }
        .environment(HostNavigator())
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
        .preferredColorScheme(.dark)
}
