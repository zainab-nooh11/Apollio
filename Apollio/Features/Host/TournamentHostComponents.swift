//
//  TournamentHostComponents.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import SwiftUI

/// Name and visibility, shared by Create Tournament and Edit Tournament.
struct TournamentDetailsCard: View {
    @Binding var name: String
    let nameError: String?
    @Binding var visibility: ContentVisibility
    @Binding var isNameFocused: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Side by side; stacked at accessibility text sizes so the titles fit.
    private var optionsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.small + 4))
            : AnyLayout(HStackLayout(spacing: AppSpacing.small + 4))
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium + 4) {
                AppTextField(title: L("Tournament name"), placeholder: L("Enter tournament name"),
                             text: $name, errorMessage: nameError,
                             autocapitalization: .words, isFocused: $isNameFocused)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Visibility"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.appTextPrimary)
                    optionsLayout {
                        ForEach(ContentVisibility.allCases) { option in
                            HostVisibilityOption(title: option.tournamentTitle, systemImage: option.tournamentIcon,
                                                 isSelected: visibility == option) {
                                visibility = option
                            }
                        }
                    }
                    Text(visibility == .public
                         ? "Players can find it in Discover."
                         : "Only you can see it. Its challenges stay public.")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                        .padding(.leading, 4)
                        .contentTransition(.opacity)
                }
                .accessibilityElement(children: .contain)
            }
            .padding(.vertical, 4)
        }
    }
}

/// A challenge's place in the play order. Filled when it's the one to play (or chosen).
struct TournamentNumberBadge: View {
    let number: Int?
    let isHighlighted: Bool

    var body: some View {
        Text(number.map(String.init) ?? "")
            .font(.appHeadline.monospacedDigit())
            .foregroundStyle(isHighlighted ? Color.white : Color.appTextPrimary)
            .frame(width: 32, height: 32)
            .background(Circle().fill(isHighlighted ? Color.brandBlue : Color.appFieldFill))
    }
}

extension ContentVisibility {
    /// Tournaments show "private" as Hidden: there's no code to join one.
    var tournamentTitle: String { self == .public ? "Public" : "Hidden" }
    var tournamentIcon: String { self == .public ? "globe" : "eye.slash" }
}

extension Tournament {
    /// The challenge to run now: a live one, otherwise the first that isn't finished.
    var currentChallenge: Challenge? {
        guard !isUnavailable else { return nil }
        return playableChallenges.first { $0.status == .live } ?? nextChallenge
    }

    /// 1-based position in the play order.
    func number(of challenge: Challenge) -> Int? {
        playableChallenges.firstIndex { $0.id == challenge.id }.map { $0 + 1 }
    }

    var badgeStyle: StatusBadge.Style? {
        if isUnavailable { return .unavailable }
        if isComplete { return .completed }
        return currentChallenge?.status.badgeStyle
    }

    /// "3 challenges · Public"
    var summaryText: String {
        "\(challengeCount) challenge\(challengeCount == 1 ? "" : "s") · \(visibility.tournamentTitle)"
    }

    /// "1 of 3 challenges completed"
    var progressText: String {
        "\(completedCount) of \(challengeCount) challenge\(challengeCount == 1 ? "" : "s") completed"
    }

    /// "Winner: Lina M.", "Next: Challenge 2 · Forts of Bahrain" or "Live now: Challenge 1 · …".
    var statusText: String {
        if isUnavailable { return "Fewer than \(Self.challengeLimits.lowerBound) challenges left" }
        if isComplete {
            guard !winners.isEmpty else { return "Finished without a winner" }
            return "\(winners.count == 1 ? "Winner" : "Winners"): \(winners.map(\.name).joined(separator: ", "))"
        }
        guard let current = currentChallenge, let number = number(of: current) else { return progressText }
        return "\(current.status == .live ? "Live now" : "Next"): Challenge \(number) · \(current.name)"
    }
}
