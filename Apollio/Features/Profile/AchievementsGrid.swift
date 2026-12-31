//
//  AchievementsGrid.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import SwiftUI

/// The player's badges as collectible medals, three per row, with no card behind them. Each track
/// has its own brand colour: blue for learning, gold for daily play, green for winning. The harder
/// badges wear a laurel wreath. The Bahrain badges are red and white, with two flags crossed behind.
/// Locked medals are grey, with a thin ring that fills
/// as the player gets closer. Tap a medal to see how to earn it. A badge earned since the last
/// visit unlocks with a small animation once it's on screen.
struct AchievementsGrid: View {
    let user: AppUser

    /// Badges already shown as earned on this device, so each one animates only once.
    @AppStorage private var seenBadges: String
    @State private var isVisible = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(user: AppUser) {
        self.user = user
        _seenBadges = AppStorage(wrappedValue: "", "profile.seenBadges.\(user.id)")
    }

    private var earned: [Achievement] { Achievement.earned(by: user) }
    private var seen: Set<String> { Set(seenBadges.split(separator: ",").map(String.init)) }

    /// Three columns line up each track's badges; fewer at larger text sizes.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : (dynamicTypeSize > .large ? 2 : 3)
        return Array(repeating: GridItem(.flexible(), spacing: AppSpacing.small, alignment: .top), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: AppSpacing.medium) {
            ForEach(Achievement.allCases) { badge in
                AchievementTile(badge: badge,
                                isEarned: badge.isEarned(by: user) && seen.contains(badge.rawValue),
                                stepsDone: badge.stepsDone(by: user))
            }
        }
        .onScrollVisibilityChange(threshold: 0.2) { visible in
            isVisible = visible
            unlockNewBadges()
        }
        .onChange(of: earned) { unlockNewBadges() }
        .sensoryFeedback(.success, trigger: seenBadges)
    }

    private func unlockNewBadges() {
        guard isVisible, earned.contains(where: { !seen.contains($0.rawValue) }) else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.3) : .spring(duration: 0.6, bounce: 0.4)) {
            seenBadges = seen.union(earned.map(\.rawValue)).sorted().joined(separator: ",")
        }
    }
}

// MARK: - Badge

private struct AchievementTile: View {
    let badge: Achievement
    let isEarned: Bool
    let stepsDone: Int

    @State private var showsDetails = false

    var body: some View {
        Button { showsDetails = true } label: {
            VStack(spacing: 6) {
                AchievementMedal(badge: badge, isEarned: isEarned,
                                 progress: Double(stepsDone) / Double(badge.goal))
                // Two lines are always reserved, so every row lines up whatever the name length.
                Text(L(badge.title))
                    .font(.appFootnote.weight(.semibold))
                    .foregroundStyle(isEarned ? Color.appTextPrimary : Color.appTextSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showsDetails) {
            details.presentationCompactAdaptation(.popover)
        }
        .accessibilityLabel("\(L(badge.title)) badge")
        .accessibilityValue(isEarned ? "Earned. \(L(badge.requirement))"
                                     : "Locked. \(L(badge.requirement)). \(stepsDone) of \(badge.goal)")
        .accessibilityHint(L("Shows how to earn it"))
    }

    /// How to earn it, and the progress so far.
    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L(badge.title))
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
            Text(L(badge.requirement))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
            Text(isEarned ? L("Earned") : L("\(stepsDone) of \(badge.goal)"))
                .font(.appFootnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(isEarned ? Color.statusLiveText : Color.brandBlueText)
                .padding(.top, 2)
        }
        .fixedSize()
        .padding(AppSpacing.medium)
    }
}

// MARK: - Medal

/// A round medal in the track's colour with a bright rim. Locked: grey, keeping the same symbol,
/// with the progress shown as a thin ring around it.
private struct AchievementMedal: View {
    let badge: Achievement
    let isEarned: Bool
    /// 0 to 1, shown only while locked.
    let progress: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 64

    var body: some View {
        ZStack {
            if badge.hasLaurels {
                HStack(spacing: size * 0.42) {
                    laurel("laurel.leading")
                    laurel("laurel.trailing")
                }
            }
            if badge.isBahraini { flags }
            medal
        }
        // Same width with or without laurels or flags, so the names line up.
        .frame(width: size * 1.6, height: size + 8)
        // One pop when it unlocks.
        .phaseAnimator([1.0, 1.15, 1.0], trigger: isEarned) { medal, scale in
            medal.scaleEffect(reduceMotion ? 1 : scale)
        } animation: { _ in .spring(duration: 0.35, bounce: 0.4) }
    }

    private var medal: some View {
        ZStack {
            if isEarned {
                // Rim, then a darker face so the white symbol stands out in light and dark mode.
                Circle().fill(LinearGradient(colors: badge.rimColors,
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle()
                    .fill(LinearGradient(colors: badge.faceColors,
                                         startPoint: .top, endPoint: .bottom))
                    .padding(size * 0.08)
                Circle()
                    .strokeBorder(.white.opacity(0.45), lineWidth: 1)
                    .padding(size * 0.14)
            } else {
                Circle().fill(Color.appFieldFill)
                Circle().strokeBorder(Color.appBorder, lineWidth: 1)
                // Progress so far, as a thin ring.
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(ringTint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(1.5)
            }
            symbol
                .foregroundStyle(isEarned ? Color.white : Color.appTextSecondary.opacity(0.7))
        }
        .frame(width: size, height: size)
        .shadow(color: isEarned && !badge.isBahraini ? badge.tint.opacity(0.35) : .clear, radius: 6, y: 3)
        .overlay(alignment: .bottomTrailing) {
            if !isEarned {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.appTextSecondary)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Color.appSurface))
                    .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 1))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .accessibilityHidden(true)
    }

    /// The badge's SF Symbol. The Tree of Life has its own drawing, because no symbol looks like it.
    @ViewBuilder
    private var symbol: some View {
        if badge == .treeOfLife {
            TreeOfLifeIcon()
                .frame(width: size * 0.4 * TreeOfLifeIcon.aspectRatio, height: size * 0.4)
        } else {
            Image(systemName: badge.systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
        }
    }

    /// Lighter in dark mode for blue and red, so the thin line shows.
    private var ringTint: Color {
        guard badge.isBahraini else { return badge.ringTint }
        return colorScheme == .dark ? badge.tint.mix(with: .white, by: 0.4) : badge.tint
    }

    /// Flags crossed behind the medal, grey until the badge is earned. The medal's glow goes behind
    /// them, so it doesn't tint the white cloth.
    private var flags: some View {
        ZStack {
            if isEarned {
                Circle().fill(badge.tint)
                    .frame(width: size, height: size)
                    .shadow(color: badge.tint.opacity(0.35), radius: 6, y: 3)
            }
            BahrainFlagPair(size: size)
                .grayscale(isEarned ? 0 : 1)
                .opacity(isEarned ? 1 : 0.5)
        }
    }

    private func laurel(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.8))
            .foregroundStyle(isEarned ? badge.tint : Color.appTextSecondary.opacity(0.3))
            .accessibilityHidden(true)
    }
}

private extension Achievement {
    /// Progress ring on a locked badge. The blue is lighter in dark mode so the thin line shows.
    var ringTint: Color { tint == .brandBlue ? .appPrimaryButton : tint.opacity(0.8) }

    /// The three Bahrain badges.
    var isBahraini: Bool {
        switch self {
        case .pearlDiver, .treeOfLife, .dhowCaptain: true
        default: false
        }
    }

    /// The earned medal: a bright rim around a darker face, or a white rim around flag red.
    var rimColors: [Color] {
        isBahraini ? [.white, Color(white: 0.86)] : [tint.mix(with: .white, by: 0.35), tint.mix(with: .black, by: 0.2)]
    }
    var faceColors: [Color] {
        isBahraini ? [tint, tint.mix(with: .black, by: 0.25)] : [tint.mix(with: .black, by: 0.1), tint.mix(with: .black, by: 0.45)]
    }

    /// One brand colour per track, and flag red for Bahrain.
    var tint: Color {
        switch self {
        case .firstSteps, .risingScholar:    .brandBlue
        case .onARoll, .weekWarrior:         .brandGold
        case .firstLaurel, .laurelChampion: .brandGreen
        case .pearlDiver, .treeOfLife, .dhowCaptain: .bahrainRed
        }
    }

    /// The harder original badges. The Bahrain badges have flags instead.
    var hasLaurels: Bool {
        switch self {
        case .risingScholar, .weekWarrior, .laurelChampion: true
        case .firstSteps, .onARoll, .firstLaurel, .pearlDiver, .treeOfLife, .dhowCaptain: false
        }
    }
}

// MARK: - Previews

/// Tap Unlock to see the animation.
private struct AchievementsPreview: View {
    @State private var user = AppUser(id: UUID().uuidString, fullName: "Alex Kareem", username: "alex", email: "")

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.large) {
                AchievementsGrid(user: user)
                Button(L("Unlock")) {
                    user.challengesPlayed = 9
                    user.longestStreak = 4
                    user.stats.challengesWon = 5
                    user.xp = 200
                    user.bahrain = BahrainProgress(finished: 5, won: 1)
                }
            }
            .padding(AppSpacing.large)
            .readableContentWidth()
        }
        .appScreenBackground()
    }
}

#Preview("Light") { AchievementsPreview().preferredColorScheme(.light) }
#Preview("Dark") { AchievementsPreview().preferredColorScheme(.dark) }
