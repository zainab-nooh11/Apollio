//
//  ChallengeSettingsView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// Challenge Settings (Figma: ChallengeSettings, -Filled, -Error). Used for new challenges
/// and drafts: name, visibility and maximum players, then save a draft or open the lobby.
/// From Create Tournament the challenge is always public, and saving it returns to the tournament.
struct ChallengeSettingsView: View {
    /// Set only when the challenge is created from Create Tournament.
    private let tournament: TournamentChallengeSetup?
    @State private var viewModel: ChallengeSettingsViewModel
    @State private var showsQuizPicker = false
    @State private var isNameFocused = false

    @Environment(HostNavigator.self) private var navigator
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?

    init(challenge: Challenge, service: any ChallengeService, tournament: TournamentChallengeSetup? = nil) {
        self.tournament = tournament
        _viewModel = State(initialValue: ChallengeSettingsViewModel(challenge: challenge, service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                if tournament != nil {
                    ScreenHeader(title: L("Set up your challenge"),
                                 subtitle: L("Players can join it once you add it. You start it later from your tournament."))
                } else {
                    ScreenHeader(title: viewModel.isEditingDraft ? L("Edit your draft") : L("Set up your challenge"),
                                 subtitle: L("Name it, choose who can join, and open the lobby when you're ready."))
                }

                quizCard
                settingsCard

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: L(message))
                        .transition(.opacity)
                }

                // In the scroll content (not pinned), so they never cover fields or messages.
                actions
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.easeOut(duration: 0.2), value: viewModel.errorMessage)
        }
        // Tap empty space to dismiss the keyboard.
        // On the background only, so it never competes with fields or buttons.
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { dismissKeyboard() }
        }
        // Swiping the form down also dismisses the keyboard. No keyboard toolbar: on iOS 26 it
        // floats over the tab bar.
        .scrollDismissesKeyboard(.immediately)
        .appScreenBackground()
        .appNavigationBar(L("Challenge Settings"))
        // In the tournament sheet, a swipe down must not lose what was typed. Back and Cancel still work.
        .interactiveDismissDisabled(viewModel.isBusy || tournament != nil)
        .navigationBarBackButtonHidden(viewModel.isBusy)
        .sheet(isPresented: $showsQuizPicker) {
            NavigationStack {
                SelectQuizView(quizService: services.quizzes, categoryService: services.categories,
                               userId: session.currentUser?.id ?? "",
                               mode: .change { quiz, categoryName in
                                   viewModel.changeQuiz(to: quiz, categoryName: categoryName)
                               },
                               usedQuizIDs: tournament?.usedQuizIDs ?? [])
            }
        }
    }

    // MARK: Sections

    /// Figma: "Selected quiz" with a Change button. The label sits above the card like the
    /// form's other labels, so the card holds just the quiz: title, category, then the counts.
    private var quizCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Selected quiz"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .padding(.leading, 4)
            AppCard {
                HStack(spacing: AppSpacing.small + 4) {
                    HostIconTile(systemImage: "book")
                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.challenge.quizTitle)
                            .font(.appHeadline)
                            .foregroundStyle(Color.appTextPrimary)
                            .lineLimit(2)
                        if !viewModel.challenge.categoryName.isEmpty {
                            Text(viewModel.challenge.categoryName)
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextSecondary)
                        }
                        Text(L(viewModel.quizDetails))
                            .font(.appFootnote)
                            .foregroundStyle(Color.appTextSecondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Selected quiz: \(viewModel.challenge.quizTitle), \(viewModel.challenge.categoryName), \(viewModel.quizDetails)")
                    Spacer(minLength: AppSpacing.small)
                    Button(L("Change")) { showsQuizPicker = true }
                        .font(.appSubheadline.weight(.semibold))
                        .foregroundStyle(Color.brandBlueText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.appFieldFill))
                        .disabled(viewModel.isBusy)
                        .accessibilityLabel(L("Change quiz"))
                }
            }
        }
    }

    private var settingsCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium + 4) {
                AppTextField(title: L("Challenge name"), placeholder: L("Enter challenge name"),
                             text: $viewModel.name, errorMessage: viewModel.nameError.map(L),
                             autocapitalization: .words, isFocused: $isNameFocused)

                if tournament != nil { publicNote } else { visibilityOptions }

                playersStepper
            }
            .padding(.vertical, 4)
        }
        .disabled(viewModel.isBusy)
    }

    /// Tournament challenges are always public, so there's nothing to choose.
    private var publicNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Visibility"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
            Label(L("Public"), systemImage: "globe")
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
            Text(L("Tournament challenges are always public."))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var visibilityOptions: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Visibility"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
            HStack(spacing: AppSpacing.small + 4) {
                ForEach(ContentVisibility.allCases) { option in
                    HostVisibilityOption(title: option.title, systemImage: option == .public ? "globe" : "lock",
                                         isSelected: viewModel.visibility == option) {
                        viewModel.visibility = option
                    }
                }
            }
            Text(viewModel.visibility == .public
                 ? L("Anyone can find and join it in Discover.")
                 : L("Only players with the challenge code can join."))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .padding(.leading, 4)
                .contentTransition(.opacity)
        }
        .accessibilityElement(children: .contain)
    }

    /// − and + from 2 to 50. The stepper turns off − at the minimum and + at the maximum, and
    /// holding a button repeats it.
    private var playersStepper: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Maximum players"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityHidden(true)
            Stepper(value: $viewModel.maxPlayers, in: Challenge.playerLimits) {
                Text("\(viewModel.maxPlayers)")
                    .font(.appHeadline.monospacedDigit())
                    .foregroundStyle(Color.appTextPrimary)
                    .contentTransition(.numericText(value: Double(viewModel.maxPlayers)))
                    .animation(.snappy, value: viewModel.maxPlayers)
            }
            .accessibilityLabel(L("Maximum players"))
            .accessibilityValue("\(viewModel.maxPlayers)")
            Text(L(viewModel.playerRangeText))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .padding(.leading, 4)
        }
    }

    @ViewBuilder
    private var actions: some View {
        if let tournament {
            PrimaryButton(title: L("Add to Tournament"), isLoading: viewModel.isBusy) {
                Task { await addToTournament(tournament) }
            }
        } else {
            hostActions
        }
    }

    private var hostActions: some View {
        VStack(spacing: AppSpacing.small + 4) {
            PrimaryButton(title: L("Continue to Lobby"), isLoading: viewModel.activeAction == .openLobby,
                          isEnabled: !viewModel.isBusy) {
                Task { await perform(.openLobby) }
            }
            SecondaryButton(title: viewModel.activeAction == .saveDraft ? L("Saving…") : L("Save Draft"),
                            isEnabled: !viewModel.isBusy) {
                Task { await perform(.saveDraft) }
            }
        }
    }

    private func dismissKeyboard() {
        isNameFocused = false
    }

    private func addToTournament(_ tournament: TournamentChallengeSetup) async {
        dismissKeyboard()
        if let saved = await viewModel.createForTournament() {
            tournament.onCreated(saved)
        } else if viewModel.nameError != nil {
            isNameFocused = true
        }
    }

    private func perform(_ action: ChallengeSettingsViewModel.Action) async {
        dismissKeyboard()
        guard let saved = await viewModel.perform(action) else {
            if viewModel.nameError != nil { isNameFocused = true }
            return
        }
        switch action {
        case .saveDraft:
            toastCenter?.show("Draft saved")
            navigator.returnToMyChallenges()
        case .openLobby:
            navigator.returnToMyChallenges(then: .lobby(saved))
        }
    }
}

#Preview("New, light") {
    NavigationStack {
        ChallengeSettingsView(challenge: Challenge(id: "new", quiz: Quiz.samples[0], categoryName: "Bahrain History",
                                                   host: AppUser(id: "player-001", fullName: "Alex Kareem",
                                                                 username: "alex", email: "player@apollio.com")),
                              service: MockChallengeService())
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
    .preferredColorScheme(.light)
}

#Preview("Draft, dark") {
    NavigationStack {
        ChallengeSettingsView(challenge: Challenge.samples[2], service: MockChallengeService())
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
    .preferredColorScheme(.dark)
}
