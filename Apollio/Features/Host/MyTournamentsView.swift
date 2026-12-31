//
//  MyTournamentsView.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import SwiftUI

/// My Tournaments: every tournament the user hosts, public and hidden, with what to do next.
struct MyTournamentsView: View {
    @State private var viewModel: MyTournamentsViewModel
    @Environment(HostNavigator.self) private var navigator

    init(service: any TournamentHostService, hostId: String) {
        _viewModel = State(initialValue: MyTournamentsViewModel(service: service, hostId: hostId))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(title: L("Your tournaments"), subtitle: viewModel.subtitle ?? " ")

                if let message = viewModel.errorMessage, viewModel.hasLoaded {
                    ErrorBanner(message: message)
                }

                content
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("My Tournaments"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ToolbarIconButton(systemImage: "plus", label: "Create tournament") { navigator.push(.createTournament) }
            }
        }
        // Runs again when returning here, so the progress is current.
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.extraLarge)
        } else if let message = viewModel.errorMessage, !viewModel.hasLoaded {
            EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load tournaments",
                           message: message, actionTitle: L("Try Again")) {
                Task { await viewModel.load() }
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.hasLoaded, viewModel.tournaments.isEmpty {
            EmptyStateView(systemImage: "flag.checkered", title: "No tournaments yet",
                           message: L("Combine 2 or 3 of your challenges. The points are added up to find the winner."),
                           actionTitle: L("Create Tournament")) {
                navigator.push(.createTournament)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.large)
        } else {
            LazyVStack(spacing: AppSpacing.small + 4) {
                ForEach(viewModel.tournaments) { tournament in
                    Button { navigator.push(.tournament(tournament)) } label: {
                        TournamentCard(tournament: tournament)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// One tournament: name, challenges, visibility, progress and what's next (same layout as My Challenges).
private struct TournamentCard: View {
    let tournament: Tournament

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                HStack(alignment: .top, spacing: AppSpacing.small + 4) {
                    HostIconTile(systemImage: "flag.checkered")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tournament.name)
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L(tournament.summaryText))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                        Text(L(tournament.progressText))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: AppSpacing.small)
                    if let style = tournament.badgeStyle { StatusBadge(style: style) }
                }

                Divider()

                HStack {
                    Text(L(tournament.statusText))
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: AppSpacing.small)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
                .font(.appSubheadline.weight(.semibold))
                .foregroundStyle(Color.brandBlueText)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: AppRadius.card))
        .accessibilityElement(children: .combine)
        .accessibilityHint(L("Opens the tournament"))
    }
}

#Preview("Light") {
    NavigationStack { MyTournamentsView(service: AppServices.preview.tournaments, hostId: "player-001") }
        .environment(HostNavigator())
        .preferredColorScheme(.light)
}

#Preview("Empty, dark") {
    NavigationStack { MyTournamentsView(service: AppServices.preview.tournaments, hostId: "nobody") }
        .environment(HostNavigator())
        .preferredColorScheme(.dark)
}
