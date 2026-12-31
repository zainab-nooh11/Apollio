//
//  MyChallengesView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// My Challenges (Figma: MyChallenges-All/Live/Waiting/Completed/Drafts/Empty).
/// Tapping a challenge opens the screen for its status. Long-press to delete a draft, waiting or live one.
struct MyChallengesView: View {
    @State private var viewModel: MyChallengesViewModel
    @Environment(HostNavigator.self) private var navigator

    init(service: any ChallengeService, tournaments: any TournamentHostService, hostId: String, scope: MyChallengesViewModel.Scope) {
        _viewModel = State(initialValue: MyChallengesViewModel(service: service, tournaments: tournaments, hostId: hostId, scope: scope))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                header

                if viewModel.scope == .all {
                    Picker(L("Show"), selection: $viewModel.filter) {
                        ForEach(MyChallengesViewModel.Filter.allCases) { Text(L($0.title)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.large)
                }

                if let message = viewModel.errorMessage, viewModel.hasLoaded {
                    ErrorBanner(message: message)
                }

                content
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.snappy, value: viewModel.filter)
        }
        .appScreenBackground()
        .appNavigationBar(viewModel.scope == .drafts ? "Drafts" : "My Challenges")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ToolbarIconButton(systemImage: "plus", label: "Create challenge") { navigator.push(.selectQuiz) }
            }
        }
        .task { await viewModel.load() }
        // Reloads on the way back from a challenge, when .task may not run again.
        .onChange(of: navigator.path) { _, path in
            guard path.last == .myChallenges else { return }
            Task { await viewModel.load() }
        }
        .refreshable { await viewModel.load() }
        .confirmationDialog(L("Delete this challenge?"),
                            isPresented: Binding(get: { viewModel.challengeToDelete != nil },
                                                 set: { if !$0 { viewModel.challengeToDelete = nil } }),
                            titleVisibility: .visible,
                            presenting: viewModel.challengeToDelete) { challenge in
            // Pass the challenge itself: closing the dialog clears `challengeToDelete`
            // before the task runs.
            Button(L("Delete Challenge"), role: .destructive) { Task { await viewModel.delete(challenge) } }
        } message: { challenge in
            Text(viewModel.deleteWarning(for: challenge))
        }
        .alert(L("This challenge can't be deleted"),
               isPresented: Binding(get: { viewModel.blockingTournament != nil },
                                    set: { if !$0 { viewModel.blockingTournament = nil } }),
               presenting: viewModel.blockingTournament) { tournament in
            Button(L("Open Tournament")) { navigator.push(.tournament(tournament)) }
            Button(L("OK"), role: .cancel) {}
        } message: { _ in
            Text(L(viewModel.blockedMessage))
        }
        .loadingOverlay(viewModel.isDeleting || viewModel.isCheckingTournaments,
                        message: viewModel.isDeleting ? L("Deleting…") : "Checking…")
        .appToast(viewModel.deletedMessage ?? "", isPresented: $viewModel.showsDeletedToast)
    }

    /// Figma: the Drafts link sits top right above the title (no eyebrow); the count is under it.
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if viewModel.scope == .all {
                draftsLink
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Text(L(viewModel.title))
                .font(.appLargeTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)
            Text(viewModel.subtitle ?? " ")   // keeps its height while loading
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Always shown, so drafts are reachable; the count appears once challenges have loaded.
    private var draftsLink: some View {
        Button { navigator.push(.drafts) } label: {
            HStack(spacing: 4) {
                Text(L("Drafts"))
                if viewModel.hasLoaded {
                    Text("\(viewModel.drafts.count)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.appFieldFill))
                        .contentTransition(.numericText())
                }
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
            }
            .font(.appSubheadline.weight(.medium))
            .foregroundStyle(Color.brandBlueText)
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(viewModel.hasLoaded ? "Drafts, \(viewModel.drafts.count)" : "Drafts")
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.extraLarge)
        } else if let message = viewModel.errorMessage, !viewModel.hasLoaded {
            EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load challenges",
                           message: message, actionTitle: L("Try Again")) {
                Task { await viewModel.load() }
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.visibleChallenges.isEmpty {
            let empty = viewModel.emptyState
            EmptyStateView(systemImage: "person.2", title: empty.title, message: empty.message,
                           actionTitle: empty.showsCreate ? "Create Challenge" : nil) {
                navigator.push(.selectQuiz)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.large)
        } else {
            LazyVStack(spacing: AppSpacing.small + 4) {
                ForEach(viewModel.visibleChallenges) { challenge in
                    card(for: challenge)
                }
            }
        }
    }

    @ViewBuilder
    private func card(for challenge: Challenge) -> some View {
        let route = HostRoute.destination(for: challenge)
        Button { if let route { navigator.push(route) } } label: {
            ChallengeCard(challenge: challenge, isOpenable: route != nil)
        }
        .buttonStyle(.appUnfaded)
        .disabled(route == nil)
        .contextMenu {
            if viewModel.canDelete(challenge) {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    Task { await viewModel.requestDelete(challenge) }
                }
            }
        }
        .accessibilityAction(named: "Delete") {
            if viewModel.canDelete(challenge) { Task { await viewModel.requestDelete(challenge) } }
        }
    }
}

/// One challenge: name, questions, visibility, creation date and status (Design Document p.25).
private struct ChallengeCard: View {
    let challenge: Challenge
    let isOpenable: Bool

    private var actionTitle: String {
        switch challenge.status {
        case .draft:     "Continue setup"
        case .waiting:   "Open lobby"
        case .live:      "View live challenge"
        case .completed: "View results"
        case .removed:   "Removed by an administrator"
        }
    }

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                HStack(alignment: .top, spacing: AppSpacing.small + 4) {
                    HostIconTile(systemImage: "trophy")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(challenge.name)
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                            .multilineTextAlignment(.leading)
                        Text(L(challenge.summaryText))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                        if let created = challenge.createdText {
                            Text(L(created))
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextSecondary)
                        }
                    }
                    Spacer(minLength: AppSpacing.small)
                    StatusBadge(style: challenge.status.badgeStyle)
                }

                Divider()

                HStack {
                    Text(L(actionTitle))
                    Spacer()
                    if isOpenable {
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    }
                }
                .font(.appSubheadline.weight(.semibold))
                .foregroundStyle(isOpenable ? Color.brandBlueText : Color.appTextSecondary)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: AppRadius.card))
        .accessibilityElement(children: .combine)
        .accessibilityHint(isOpenable ? actionTitle : "")
    }
}

#Preview("Light") {
    NavigationStack {
        MyChallengesView(service: MockChallengeService(), tournaments: AppServices.preview.tournaments, hostId: "player-001", scope: .all)
    }
    .environment(HostNavigator())
    .preferredColorScheme(.light)
}

#Preview("Empty, dark") {
    NavigationStack {
        MyChallengesView(service: MockChallengeService(challenges: []), tournaments: AppServices.preview.tournaments, hostId: "player-001", scope: .all)
    }
    .environment(HostNavigator())
    .preferredColorScheme(.dark)
}
