//
//  ManageTournamentView.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import SwiftUI

/// Manage Tournament: the challenge to start next, the play order, the winner and the overall
/// leaderboard. Each challenge runs in its usual lobby and live screens.
struct ManageTournamentView: View {
    @State private var viewModel: ManageTournamentViewModel

    @Environment(HostNavigator.self) private var navigator
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?

    init(tournament: Tournament, service: any TournamentHostService) {
        _viewModel = State(initialValue: ManageTournamentViewModel(tournament: tournament, service: service))
    }

    private var tournament: Tournament { viewModel.tournament }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                if viewModel.isMissing {
                    EmptyStateView(systemImage: "flag.checkered", title: "Tournament deleted",
                                   message: L("This tournament no longer exists. Its challenges are still in My Challenges."),
                                   actionTitle: L("Back to My Tournaments")) {
                        navigator.returnToMyTournaments()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    content
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.easeOut(duration: 0.2), value: viewModel.errorMessage)
        }
        .appScreenBackground()
        .appNavigationBar(L("Tournament"))
        .navigationBarBackButtonHidden(viewModel.isBusy)
        .toolbar {
            if !viewModel.isMissing {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Tournament options", systemImage: "ellipsis") {
                        Button("Edit", systemImage: "pencil") { viewModel.startEditing() }
                        Button("Delete", systemImage: "trash", role: .destructive) { viewModel.confirmsDelete = true }
                    }
                    .tint(Color.appTextPrimary)
                    .disabled(viewModel.isBusy)
                }
            }
        }
        // Runs again when returning from a lobby or results, so the next challenge is current.
        .task { await viewModel.load() }
        // Reloads on the way back from a challenge, when .task may not run again.
        .onChange(of: navigator.path) { _, path in
            guard case .tournament(let open)? = path.last, open.id == viewModel.tournament.id else { return }
            Task { await viewModel.load() }
        }
        .refreshable { await viewModel.load() }
        .alert(L("Delete this tournament?"), isPresented: $viewModel.confirmsDelete) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Delete"), role: .destructive) { Task { await delete() } }
        } message: {
            Text(L("“\(tournament.name)” and its overall leaderboard will be gone for everyone. The challenges and their own results stay."))
        }
        .sheet(isPresented: $viewModel.showsEdit) {
            EditTournamentSheet(viewModel: viewModel) { toastCenter?.show("Tournament updated") }
        }
        .loadingOverlay(viewModel.isDeleting, message: L("Deleting…"))
    }

    @ViewBuilder
    private var content: some View {
        header

        if let message = viewModel.errorMessage {
            ErrorBanner(message: message)
                .transition(.opacity)
        }

        if !tournament.isUnavailable {
            TournamentProgressCard(tournament: tournament)
        }

        if tournament.visibility == .private, !tournament.isUnavailable {
            hiddenCard
        }

        if tournament.isUnavailable {
            unavailableCard
        } else if tournament.isComplete {
            winnerCard
        } else if let step = viewModel.nextStep {
            nextCard(step)
        }

        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: L("Challenges"))
            challengesCard
            if viewModel.hasRemovedChallenge {
                Text(L("An administrator removed a challenge. It isn't counted in the progress or the leaderboard."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
                    .padding(.leading, 4)
            }
        }

        if !tournament.isUnavailable {
            leaderboard
        }

        if tournament.isComplete {
            SecondaryButton(title: L("Back to Host Dashboard")) { navigator.returnToDashboard() }
        }
    }

    // MARK: Sections

    private var leaderboard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HostSectionTitle(title: viewModel.leaderboardTitle)
            if tournament.standings.isEmpty {
                TournamentNoResultsCard()
            } else {
                StandingsList(results: tournament.standings, questionCount: tournament.questionCount)
            }
            Text(L("Points from every completed challenge are added up. Ties go to the most correct answers, then the fastest time."))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .padding(.leading, 4)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(tournament.name)
                .font(.appLargeTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(L(tournament.summaryText))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var unavailableCard: some View {
        AppCard {
            HStack(alignment: .top, spacing: AppSpacing.small + 4) {
                HostIconTile(systemImage: "exclamationmark.triangle")
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Tournament unavailable"))
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                    Text(L("Challenges were removed by an administrator and fewer than \(Tournament.challengeLimits.lowerBound) are left, so it can't continue and has no winner.\(tournament.challengeCount > 0 ? " The challenge that's left still works as a normal challenge." : "")"))
                        .font(.appSubheadline)
                        .foregroundStyle(Color.appTextSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var hiddenCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                HStack(spacing: AppSpacing.small + 4) {
                    HostIconTile(systemImage: "eye.slash")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Hidden from players"))
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                        Text(L("Publish it to show it in Discover."))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
                SecondaryButton(title: viewModel.isPublishing ? "Publishing…" : "Publish Tournament",
                                isEnabled: !viewModel.isBusy) {
                    Task { if await viewModel.publish() { toastCenter?.show("Tournament published") } }
                }
            }
        }
    }

    /// The one thing to do now: open the next lobby, or return to the live challenge.
    private func nextCard(_ step: (challenge: Challenge, place: String, hint: String, buttonTitle: String)) -> some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(step.challenge.name)
                        .font(.appTitle)
                        .foregroundStyle(Color.appTextPrimary)
                    Text(L(step.place))
                        .font(.appSubheadline.weight(.semibold))
                        .foregroundStyle(Color.appTextPrimary)
                    Text(L(step.hint))
                        .font(.appSubheadline)
                        .foregroundStyle(Color.appTextSecondary)
                }
                .accessibilityElement(children: .combine)
                PrimaryButton(title: step.buttonTitle, isEnabled: !viewModel.isBusy) { open(step.challenge) }
            }
        }
    }

    private var winnerCard: some View {
        let winners = tournament.winners
        return AppCard {
            HStack(spacing: AppSpacing.medium) {
                HostIconTile(systemImage: "trophy", tint: .brandGold, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(winners.isEmpty ? L("No winner") : winners.map(\.name).joined(separator: ", "))
                        .font(.appTitle)
                        .foregroundStyle(Color.appTextPrimary)
                    Text(winners.first.map { tournament.winnerText(points: $0.score) } ?? L("Nobody scored any points."))
                        .font(.appSubheadline)
                        .foregroundStyle(Color.appTextSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var challengesCard: some View {
        let challenges = tournament.playableChallenges
        if challenges.isEmpty {
            messageCard("The challenges in this tournament were removed. You can delete it from the menu above.")
        } else {
            AppCard {
                VStack(spacing: 0) {
                    ForEach(Array(challenges.enumerated()), id: \.element.id) { index, challenge in
                        Button { open(challenge) } label: {
                            ManagedChallengeRow(number: index + 1, challenge: challenge,
                                                orderText: tournament.orderText(for: challenge, current: tournament.currentChallenge),
                                                isUpNext: viewModel.isUpNext(challenge),
                                                isCurrent: challenge.id == tournament.currentChallenge?.id,
                                                isOpenable: viewModel.canOpen(challenge))
                        }
                        .buttonStyle(.appUnfaded)
                        .disabled(!viewModel.canOpen(challenge) || viewModel.isBusy)
                        if index < challenges.count - 1 {
                            Divider().padding(.leading, 48)
                        }
                    }
                }
                .padding(.vertical, -AppSpacing.small)
            }
        }
    }

    private func messageCard(_ message: String) -> some View {
        AppCard {
            Text(L(message))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
        }
    }

    // MARK: Actions

    private func open(_ challenge: Challenge) {
        guard let route = HostRoute.destination(for: challenge) else { return }
        navigator.push(route)
    }

    private func delete() async {
        guard await viewModel.delete() else { return }
        toastCenter?.show("Tournament deleted")
        navigator.returnToMyTournaments()
    }
}

/// One challenge in play order: number, name, status, and a chevron when it can be opened.
private struct ManagedChallengeRow: View {
    let number: Int
    let challenge: Challenge
    /// "After challenge 1", instead of the badge.
    let orderText: String?
    let isUpNext: Bool
    let isCurrent: Bool
    let isOpenable: Bool

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            TournamentNumberBadge(number: number, isHighlighted: isCurrent)
            VStack(alignment: .leading, spacing: 4) {
                Text(challenge.name)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
                if let orderText {
                    Text(L(orderText))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                } else {
                    // Side by side when both fit on one line; otherwise "Up next" goes below.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { statusAndUpNext }.fixedSize()
                        VStack(alignment: .leading, spacing: 4) { statusAndUpNext }
                    }
                }
            }
            Spacer(minLength: 0)
            if isOpenable {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.appTextSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, AppSpacing.small + 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var statusAndUpNext: some View {
        StatusBadge(style: challenge.status.badgeStyle)
            .lineLimit(1)
            .minimumScaleFactor(0.7)   // only the largest accessibility sizes need it
        if isUpNext {
            Text(L("Up next"))
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.brandBlueText)
        }
    }
}

/// Edit Tournament: name and visibility. The challenges can't change.
private struct EditTournamentSheet: View {
    @Bindable var viewModel: ManageTournamentViewModel
    let onSaved: () -> Void

    @State private var isNameFocused = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    TournamentDetailsCard(name: $viewModel.editName, nameError: viewModel.editNameError,
                                          visibility: $viewModel.editVisibility, isNameFocused: $isNameFocused)
                        .disabled(viewModel.isSaving)
                    if let message = viewModel.editError {
                        ErrorBanner(message: message)
                    }
                    PrimaryButton(title: L("Save Changes"), isLoading: viewModel.isSaving) {
                        isNameFocused = false
                        Task {
                            if await viewModel.requestSave() { onSaved() }
                            if viewModel.editNameError != nil { isNameFocused = true }
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.medium)
                .readableContentWidth()
            }
            .scrollDismissesKeyboard(.immediately)
            .appScreenBackground()
            .appNavigationBar(L("Edit Tournament"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .disabled(viewModel.isSaving)
                }
            }
            .interactiveDismissDisabled(viewModel.isSaving)
            .alert(L("Hide this tournament?"), isPresented: $viewModel.confirmsHide) {
                Button(L("Cancel"), role: .cancel) {}
                Button(L("Hide")) { Task { if await viewModel.saveEdits() { onSaved() } } }
            } message: {
                Text(L("Players won't see it or its leaderboard in Discover until you publish it again. Its challenges stay public."))
            }
        }
    }
}

#Preview("Light") {
    let services = AppServices.preview
    NavigationStack { ManageTournamentView(tournament: Tournament.hostSamples[0], service: services.tournaments) }
        .environment(HostNavigator())
        .preferredColorScheme(.light)
}

#Preview("Unavailable") {
    let challenges = MockChallengeService()
    let cancelled = Tournament(id: "gone", name: "Heritage Cup", hostName: "Alex Kareem", categoryName: "Bahrain History",
                               challenges: Challenge.samples.filter { $0.id == "ch-wait-2" }, hostId: "player-001")
    NavigationStack {
        ManageTournamentView(tournament: cancelled,
                             service: MockTournamentHostService(challenges: challenges, tournaments: [cancelled]))
    }
    .environment(HostNavigator())
}

#Preview("Finished, dark") {
    // Two finished challenges, so the winner shows.
    var second = Challenge.samples.first { $0.status == .completed }!
    let _ = second.id = "ch-done-2"
    let finishedChallenges = [Challenge.samples.first { $0.status == .completed }!, second]
    let finished = Tournament(id: "done", name: "Heritage Cup", hostName: "Alex Kareem", categoryName: "Bahrain History",
                              challenges: finishedChallenges, hostId: "player-001")
    let challenges = MockChallengeService(challenges: finishedChallenges)
    NavigationStack {
        ManageTournamentView(tournament: finished,
                             service: MockTournamentHostService(challenges: challenges, tournaments: [finished]))
    }
    .environment(HostNavigator())
    .preferredColorScheme(.dark)
}
