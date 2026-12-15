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
    @Environment(HostNavigator.self) private var navigator
    @Environment(\.selectTab) private var selectTab
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var summary: HomeSummary { HomeSummary(user: session.currentUser) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, AppSpacing.large)
                    .padding(.top, AppSpacing.small)
                    .padding(.bottom, AppSpacing.large)
                    .readableContentWidth()
                    .appHeaderBanner()

                VStack(alignment: .leading, spacing: AppSpacing.extraLarge) {
                    quickActions
                    recentPlays
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
                .readableContentWidth()
            }
        }
        .appScreenBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Header (Figma: gradient header)

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(summary.greeting)
                        .font(.appSubheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))
                    Text("Ready to Play?")
                        .font(.appLargeTitle)
                        .foregroundStyle(.white)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                Button { selectTab(.profile) } label: {
                    Text(summary.initials)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(.white.opacity(0.2)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Profile")
            }

            progress
                .padding(.top, AppSpacing.medium + 4)
        }
    }

    private var progress: some View {
        // One card split in two (stacked at accessibility text sizes).
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ProgressItem(systemImage: "trophy", value: summary.levelText, label: summary.xpText)
            Divider()
                .padding(stacked ? .horizontal : .vertical, 14)
            ProgressItem(systemImage: "flame", value: summary.streakText, label: "Current streak")
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(RoundedRectangle(cornerRadius: AppRadius.field + 4, style: .continuous).fill(Color.appSurface))
        .appCardShadow()
    }

    // MARK: Quick actions

    /// Join (the core activity) is a full-width row on top; Host and Create share the row below.
    /// The layout sets the hierarchy, so all three cards share one style. Stacked at accessibility sizes.
    private var quickActions: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: "What would you like to do?")

            QuickActionCard(systemImage: "rectangle.and.pencil.and.ellipsis", title: "Join a challenge",
                            subtitle: "Enter a code or browse public challenges", style: .row) {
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
        }
    }

    // MARK: Recent plays

    /// Results are written by the live challenge (Feature 4), so there's nothing to list yet.
    /// Shows an honest empty state rather than sample rows.
    private var recentPlays: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: "Recent plays")
            // One card: the empty state is also the way to find a challenge.
            Button { selectTab(.play) } label: {
                AppCard {
                    HStack(spacing: AppSpacing.small + 4) {
                        HostIconTile(systemImage: "clock.arrow.circlepath", size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("No plays yet")
                                .font(.appHeadline)
                                .foregroundStyle(Color.appTextPrimary)
                            Text("Find a challenge to play. Your scores will appear here.")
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
            .accessibilityHint("Opens Play")
        }
    }
}

/// Display values for the header, from the signed-in user's profile.
private struct HomeSummary {
    let user: AppUser?

    private var firstName: String? {
        user?.fullName.split(separator: " ").first.map(String.init)
    }

    var greeting: String { firstName.map { "Welcome back, \($0)!" } ?? "Welcome back!" }

    /// "AK" for "Alex Kareem".
    var initials: String {
        let letters = (user?.fullName ?? "").split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    var levelText: String { "Level \(user?.level ?? 1)" }
    var xpText: String { "\((user?.xp ?? 0).formatted()) XP" }

    var streakText: String {
        let days = user?.streak ?? 0
        return "\(days) day\(days == 1 ? "" : "s")"
    }
}

/// One half of the level and streak card on the banner (Figma: Progress / XP and Streak).
private struct ProgressItem: View {
    let systemImage: String
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: AppSpacing.small + 4) {
            Image(systemName: systemImage)
                .font(.title3.weight(.medium))
                .foregroundStyle(Color.brandGold)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.appHeadline.monospacedDigit())
                    .foregroundStyle(Color.appTextPrimary)
                Text(label)
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            // One line each, so the two halves line up.
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Quick action (Figma: Join a challenge / Host a challenge / Create a quiz).
/// Same surface, radius, shadow and icon tile as the app's other cards.
private struct QuickActionCard: View {
    enum Style {
        /// Full width: icon, title and subtitle in a row, with a chevron.
        case row
        /// Half width: icon on top, title at the bottom.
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
        Text(title)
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
                    Text(subtitle)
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

    private var tile: some View {
        VStack(alignment: .leading, spacing: 0) {
            HostIconTile(systemImage: systemImage, size: 38)
            Spacer(minLength: AppSpacing.medium)
            titleText
        }
        // Compact minimum; large text grows both tiles together.
        .frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity, alignment: .topLeading)
    }
}

#Preview("Light") {
    NavigationStack { HomeView() }
        .environment(HostNavigator())
        .environment(SessionManager.preview)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { HomeView() }
        .environment(HostNavigator())
        .environment(SessionManager.preview)
        .preferredColorScheme(.dark)
}
