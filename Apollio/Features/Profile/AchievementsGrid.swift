//
//  AchievementsGrid.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import SwiftUI

/// The player's badges as separate tiles. Each track has its own brand colour: blue for learning,
/// gold for daily play, green for winning. The harder badge of each track wears a laurel wreath.
/// A badge earned since the last visit unlocks with a small animation once it's on screen.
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

    /// Three columns line up each track's two badges; fewer at larger text sizes.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : (dynamicTypeSize > .xLarge ? 2 : 3)
        return Array(repeating: GridItem(.flexible(), spacing: AppSpacing.small + 2), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: AppSpacing.small + 2) {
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
            seenBadges = earned.map(\.rawValue).joined(separator: ",")
        }
    }
}

// MARK: - Tile

private struct AchievementTile: View {
    let badge: Achievement
    let isEarned: Bool
    let stepsDone: Int

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: AppRadius.field + 4, style: .continuous) }

    var body: some View {
        VStack(spacing: 6) {
            AchievementMedal(badge: badge, isEarned: isEarned)
                .padding(.bottom, 2)

            // Two lines are always reserved, so every tile lines up whatever the text length.
            Text(badge.title)
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(isEarned ? Color.appTextPrimary : Color.appTextSecondary)
                .lineLimit(2, reservesSpace: true)
            Text(badge.requirement)
                .font(.caption2)
                .foregroundStyle(Color.appTextSecondary)
                .lineLimit(2, reservesSpace: true)

            status
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.85)
        .padding(.horizontal, AppSpacing.small)
        .padding(.vertical, AppSpacing.small + 4)
        .frame(maxWidth: .infinity)
        .background(shape.fill(badge.tint.opacity(isEarned ? 0.14 : 0)))
        .background(shape.fill(Color.appSurface))
        .overlay(shape.strokeBorder(badge.tint.opacity(isEarned ? 0.6 : 0), lineWidth: 1.5))
        .appCardShadow()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.title) badge")
        .accessibilityValue(isEarned ? "Earned. \(badge.requirement)"
                                     : "Locked. \(badge.requirement). \(stepsDone) of \(badge.goal)")
    }

    /// "Earned", or a small progress bar in the same space.
    private var status: some View {
        Label("Earned", systemImage: "checkmark")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Color.appTextPrimary)
            .labelIconToTitleSpacing(3)
            .opacity(isEarned ? 1 : 0)
            .overlay {
                if !isEarned {
                    ProgressView(value: Double(stepsDone), total: Double(badge.goal))
                        .tint(badge.tint)
                        .frame(width: 64)
                }
            }
    }
}

// MARK: - Medal

/// A coin in the track's colour. Locked: a flat grey coin with a lock, keeping the same symbol.
private struct AchievementMedal: View {
    let badge: Achievement
    let isEarned: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let size: CGFloat = 48

    var body: some View {
        HStack(spacing: 1) {
            if badge.hasLaurels { laurel("laurel.leading") }
            coin
            if badge.hasLaurels { laurel("laurel.trailing") }
        }
        // One pop when it unlocks.
        .phaseAnimator([1.0, 1.18, 1.0], trigger: isEarned) { medal, scale in
            medal.scaleEffect(reduceMotion ? 1 : scale)
        } animation: { _ in .spring(duration: 0.35, bounce: 0.4) }
    }

    private var coin: some View {
        Image(systemName: badge.systemImage)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(isEarned ? Color.white : Color.appTextSecondary.opacity(0.75))
            .frame(width: size, height: size)
            .background {
                Circle().fill(Color.appFieldFill)
                // Darkened so the white symbol stands out in light and dark mode.
                Circle()
                    .fill(LinearGradient(colors: [badge.tint.mix(with: .black, by: 0.15), badge.tint.mix(with: .black, by: 0.45)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .opacity(isEarned ? 1 : 0)
            }
            .overlay {
                Circle()
                    .strokeBorder(.white.opacity(isEarned ? 0.5 : 0), lineWidth: 1.5)
                    .padding(3)
            }
            .overlay(alignment: .bottomTrailing) {
                if !isEarned {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.appTextSecondary)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Color.appSurface))
                        .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 1))
                        .transition(.scale.combined(with: .opacity))
                }
            }
    }

    private func laurel(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 30))
            .foregroundStyle(isEarned ? badge.tint : Color.appTextSecondary.opacity(0.35))
    }
}

private extension Achievement {
    /// One brand colour per track.
    var tint: Color {
        switch self {
        case .firstSteps, .risingScholar:   .brandBlue
        case .onARoll, .weekWarrior:        .brandGold
        case .firstLaurel, .laurelChampion: .brandGreen
        }
    }

    /// The harder badge of each track.
    var hasLaurels: Bool {
        switch self {
        case .risingScholar, .weekWarrior, .laurelChampion: true
        case .firstSteps, .onARoll, .firstLaurel: false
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
                Button("Unlock") {
                    user.challengesPlayed = 9
                    user.longestStreak = 4
                    user.stats.challengesWon = 5
                    user.level = 3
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
