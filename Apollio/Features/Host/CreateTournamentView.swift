//
//  CreateTournamentView.swift
//  Apollio
//
//  Created by Zainab Nooh on 27/12/2026.
//

import SwiftUI

/// Create Tournament: name, visibility, and the challenges in play order (tap order).
struct CreateTournamentView: View {
    @State private var viewModel: CreateTournamentViewModel
    @State private var isNameFocused = false

    @Environment(HostNavigator.self) private var navigator
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?

    init(service: any TournamentHostService, challengeService: any ChallengeService, host: AppUser) {
        _viewModel = State(initialValue: CreateTournamentViewModel(service: service, challengeService: challengeService, host: host))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                ScreenHeader(title: L("Set up your tournament"),
                             subtitle: L("Players' points from every challenge are added up to find the winner."))
                content
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.easeOut(duration: 0.2), value: viewModel.errorMessage)
        }
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { isNameFocused = false }
        }
        .scrollDismissesKeyboard(.immediately)
        .appScreenBackground()
        .appNavigationBar(L("Create Tournament"))
        .navigationBarBackButtonHidden(viewModel.isCreating)
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
        .alert(L("Create this tournament?"), isPresented: $viewModel.confirmsCreate) {
            Button(L("Cancel"), role: .cancel) {}
            Button(L("Create")) { Task { await create() } }
        } message: {
            Text("\(viewModel.orderText)\n\nThe challenges and their order can't be changed later.")
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.extraLarge)
        } else if let message = viewModel.loadError, !viewModel.hasLoaded {
            EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load your challenges",
                           message: message, actionTitle: L("Try Again")) {
                Task { await viewModel.load() }
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.hasLoaded, !viewModel.hasEnoughChallenges {
            EmptyStateView(systemImage: "trophy", title: "You need 2 challenges",
                           message: L("Open the lobby of at least 2 public challenges with different quizzes first. Challenges that are private, already started or in another tournament can't be added."),
                           actionTitle: L("Host a Challenge")) {
                navigator.push(.selectQuiz)
            }
            .frame(maxWidth: .infinity)
        } else if viewModel.hasLoaded {
            TournamentDetailsCard(name: $viewModel.name, nameError: viewModel.nameError,
                                  visibility: $viewModel.visibility, isNameFocused: $isNameFocused)
                .disabled(viewModel.isCreating)

            challengePicker

            if let message = viewModel.errorMessage ?? viewModel.loadError {
                ErrorBanner(message: message)
                    .transition(.opacity)
            }

            PrimaryButton(title: L("Create Tournament"), isLoading: viewModel.isCreating) {
                isNameFocused = false
                viewModel.requestCreate()
                if viewModel.nameError != nil { isNameFocused = true }
            }
        }
    }

    private var challengePicker: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            VStack(alignment: .leading, spacing: 4) {
                HostSectionTitle(title: L("Choose 2 or 3 challenges"))
                Text(L("Tap them in the order you want to play them. Each one needs a different quiz."))
                    .font(.appSubheadline)
                    .foregroundStyle(Color.appTextSecondary)
            }
            AppCard {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.challenges) { challenge in
                        TournamentChoiceRow(challenge: challenge, position: viewModel.position(of: challenge),
                                            disabledReason: viewModel.disabledReason(for: challenge)) {
                            isNameFocused = false
                            viewModel.toggle(challenge)
                        }
                        .disabled(!viewModel.canToggle(challenge) || viewModel.isCreating)
                        if challenge.id != viewModel.challenges.last?.id {
                            Divider().padding(.leading, 48)
                        }
                    }
                }
                .padding(.vertical, -AppSpacing.small)
            }
            if let message = viewModel.selectionError {
                Label(message, systemImage: "exclamationmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.appError)
                    .padding(.leading, 4)
            }
        }
    }

    private func create() async {
        guard let created = await viewModel.create() else { return }
        toastCenter?.show("Tournament created")
        navigator.returnToMyTournaments(then: .tournament(created))
    }
}

/// A challenge to add: its place in the play order once chosen, its name and quiz. When it can't be
/// chosen it says why, at full contrast (not faded) so the reason is readable.
private struct TournamentChoiceRow: View {
    let challenge: Challenge
    let position: Int?
    let disabledReason: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.medium) {
                TournamentNumberBadge(number: position, isHighlighted: position != nil)
                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.name)
                        .font(.appHeadline)
                        .foregroundStyle(disabledReason == nil ? Color.appTextPrimary : Color.appTextSecondary)
                    Text([challenge.quizTitle, challenge.questionCountText].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextSecondary)
                    if let disabledReason {
                        Text(disabledReason)
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Color.appTextPrimary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: position != nil ? "checkmark.circle.fill" : disabledReason == nil ? "plus.circle" : "nosign")
                    .font(.title3)
                    .foregroundStyle(position == nil ? Color.appTextSecondary : Color.brandBlueText)
            }
            .padding(.vertical, AppSpacing.small + 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.appUnfaded)
        .animation(.easeOut(duration: 0.15), value: position)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(challenge.name), \(challenge.quizTitle), \(challenge.questionCountText)")
        .accessibilityValue(position.map { "Challenge \($0)" } ?? disabledReason ?? "Not chosen")
        .accessibilityAddTraits(position == nil ? .isButton : [.isButton, .isSelected])
    }
}

#Preview("Light") {
    let challenges = MockChallengeService()
    NavigationStack {
        CreateTournamentView(service: MockTournamentHostService(challenges: challenges, tournaments: []),
                             challengeService: challenges,
                             host: AppUser(id: "player-001", fullName: "Alex Kareem", username: "alex", email: "player@apollio.com"))
    }
    .environment(HostNavigator())
    .preferredColorScheme(.light)
}

#Preview("Not enough challenges, dark") {
    let challenges = MockChallengeService(challenges: [])
    NavigationStack {
        CreateTournamentView(service: MockTournamentHostService(challenges: challenges, tournaments: []),
                             challengeService: challenges,
                             host: AppUser(id: "player-001", fullName: "Alex Kareem", username: "alex", email: "player@apollio.com"))
    }
    .environment(HostNavigator())
    .preferredColorScheme(.dark)
}
