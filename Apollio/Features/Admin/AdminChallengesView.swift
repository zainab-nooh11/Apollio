//
//  AdminChallengesView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

struct AdminChallengesView: View {
    @State private var viewModel: AdminChallengesViewModel

    init(viewModel: AdminChallengesViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: L("ADMIN"), title: L("Search Challenges"))

                AppSearchBar(text: $viewModel.searchText, placeholder: L("Search challenges"))

                Picker(L("Show"), selection: $viewModel.filter) {
                    ForEach(ChallengeFilter.allCases) { filter in
                        Text(L(filter.title)).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load the challenges. Pull down to try again."))
                }

                if viewModel.isLoading {
                    ProgressView()
                        .padding(.top, AppSpacing.extraLarge)
                } else if viewModel.visibleChallenges.isEmpty {
                    EmptyStateView(
                        systemImage: "trophy",
                        title: L("No challenges found"),
                        message: L("Try a different search or filter.")
                    )
                } else {
                    AdminListCard {
                        ForEach(viewModel.visibleChallenges) { challenge in
                            if challenge.id != viewModel.visibleChallenges.first?.id {
                                AdminRowDivider()
                            }
                            NavigationLink(value: ChallengeDetailRoute(challengeID: challenge.id)) {
                                ChallengeRow(challenge: challenge)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(L("Tap a challenge to view its details"))
                        .font(.appBody)
                        .foregroundStyle(Color.appTextSecondary)
                        .padding(.top, AppSpacing.small)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await viewModel.load() }
        .appScreenBackground()
        .appNavigationBar(L("Challenges"))
        .task { await viewModel.load() }
    }
}

// MARK: - Tag colors (Figma: Public green, Private gold, Live blue, Reported red)

extension ManagedChallenge {
    var tagColor: Color {
        switch state {
        case .reported: Color.appError
        case .live:     Color.brandBlueText
        case .waiting:
            switch visibility {
            case .publicChallenge:  Color.brandGreen
            case .privateChallenge: Color.brandGold
            }
        }
    }
}

private struct ChallengeRow: View {
    let challenge: ManagedChallenge

    var body: some View {
        HStack(spacing: 12) {
            AdminIconTile(systemImage: "trophy")

            VStack(alignment: .leading, spacing: 2) {
                Text(challenge.name)
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
                Text("\(L("Quiz")): \(challenge.quizTitle) · \(challenge.hostName)")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: AppSpacing.small)

            AdminStatusText(title: challenge.listTag, color: challenge.tagColor)

            Image(systemName: "chevron.right")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Challenges") {
    NavigationStack {
        AdminChallengesView(viewModel: .init(service: MockAdminContentService()))
    }
}

#Preview("Challenges – Dark") {
    NavigationStack {
        AdminChallengesView(viewModel: .init(service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
