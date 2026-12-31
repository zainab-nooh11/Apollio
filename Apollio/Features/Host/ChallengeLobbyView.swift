//
//  ChallengeLobbyView.swift
//  Apollio
//
//  Created by Zainab Nooh on 12/12/2026.
//

import SwiftUI
import UIKit

/// Challenge Lobby (Figma: ChallengeLobby; Design Document p.32). Shows the join code, the
/// joined players and whether they're ready, updating live, and lets the host start.
struct ChallengeLobbyView: View {
    @State private var viewModel: ChallengeLobbyViewModel
    @Environment(HostNavigator.self) private var navigator
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?

    init(challenge: Challenge, service: any ChallengeService, tournaments: any TournamentHostService) {
        _viewModel = State(initialValue: ChallengeLobbyViewModel(challenge: challenge, service: service,
                                                                 tournaments: tournaments))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                header
                codeCard

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message)
                        .transition(.opacity)
                }

                playersSection
                startSection
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.snappy, value: viewModel.players)
            .animation(.easeOut(duration: 0.2), value: viewModel.errorMessage)
        }
        .appScreenBackground()
        .appNavigationBar(L("Lobby"))
        .navigationBarBackButtonHidden(viewModel.isStarting)
        .task { await viewModel.listen() }
        .task { try? await viewModel.checkTournamentOrder() }
        .onChange(of: viewModel.startedChallenge) { _, started in
            if let started { navigator.replaceTop(with: .live(started)) }
        }
        .confirmationDialog(L("Start the challenge?"), isPresented: $viewModel.confirmsStart, titleVisibility: .visible) {
            Button(L("Start Challenge")) {
                Task {
                    await viewModel.start()
                }
             }
        } message: {
            Text(L("\(viewModel.readyCount) of \(viewModel.players.count) players are ready."))
        }
    }

    // MARK: Sections

    /// Figma: challenge name, then quiz and question count.
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.challenge.name)
                .font(.appLargeTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(L(viewModel.quizSummary))
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Figma: "CHALLENGE CODE" card. Copy and Share replace the decorative icon.
    private var codeCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                HStack(alignment: .center, spacing: AppSpacing.small) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("CHALLENGE CODE"))
                            .font(.appCaption)
                            .foregroundStyle(Color.brandBlueText)
                        Text(viewModel.challenge.displayCode)
                            .font(.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(Color.appTextPrimary)
                            .textSelection(.enabled)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Challenge code \(viewModel.challenge.code.map(String.init).joined(separator: " "))")

                    Spacer(minLength: 0)

                    Button(action: copyCode) {
                        Image(systemName: "doc.on.doc")
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color.appFieldFill))
                    }
                    .accessibilityLabel(L("Copy code"))

                    ShareLink(item: viewModel.shareMessage) {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color.appFieldFill))
                    }
                    .accessibilityLabel(L("Share code"))
                }
                .font(.body.weight(.medium))
                .foregroundStyle(Color.brandBlueText)
                .buttonStyle(.plain)

                Text(L(viewModel.visibilityText))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
        }
    }

    /// Figma: "Players · 3/4 ready", then the list.
    private var playersSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(L("Players"))
                    .font(.appTitle)
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: AppSpacing.small)
                Text(L([viewModel.playerCountText, viewModel.readyText].compactMap { $0 }.joined(separator: " · ")))
                    .font(.appSubheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(Color.appTextSecondary)
                    .contentTransition(.numericText())
                    .accessibilityLabel("\(viewModel.joinedCount) of \(viewModel.challenge.maxPlayers) players joined, \(viewModel.readyCount) ready")
            }

            if !viewModel.hasLoadedPlayers && viewModel.errorMessage == nil {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppSpacing.large)
            } else if viewModel.players.isEmpty {
                AppCard {
                    HStack(spacing: AppSpacing.small + 4) {
                        HostIconTile(systemImage: "person.2", size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("No players yet"))
                                .font(.appHeadline)
                                .foregroundStyle(Color.appTextPrimary)
                            Text(L("Share the code. Players appear here as they join."))
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                }
            } else {
                AppCard {
                    // Same 18pt gap at the card's edges and on both sides of each divider.
                    LazyVStack(spacing: AppSpacing.small) {
                        ForEach(viewModel.players) { player in
                            PlayerRow(player: player)
                                .reportOnLongPress(ReportTarget(kind: .user, id: player.id, title: player.name),
                                                   service: PlayerReporting.service)
                            if player.id != viewModel.players.last?.id {
                                Divider().padding(.leading, 56)
                            }
                        }
                    }
                    .padding(.vertical, -AppSpacing.small)
                }
            }
        }
    }

    /// In the scroll content, so it never covers the list (CLAUDE.md layout rule).
    private var startSection: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: L("Start Challenge"), isLoading: viewModel.isStarting, isEnabled: viewModel.canStart) {
                Task { await viewModel.requestStart() }
            }
            Text(L(viewModel.startHint))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private func copyCode() {
        UIPasteboard.general.string = viewModel.challenge.code
        toastCenter?.show("Code copied")
    }
}

/// One joined player (Figma: avatar tile, name, status line and Ready / Waiting).
private struct PlayerRow: View {
    let player: ChallengePlayer

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            HostIconTile(systemImage: "person")
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(1)
                Text(player.isReady ? L("Ready to play") : L("Getting ready…"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            Spacer(minLength: AppSpacing.small)
            Text(player.isReady ? L("Ready") : L("Waiting"))
                .font(.appSubheadline.weight(.medium))
                .foregroundStyle(player.isReady ? Color.statusLiveText : Color.statusWaitingText)
        }
        .padding(.vertical, AppSpacing.small + 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    NavigationStack {
        ChallengeLobbyView(challenge: Challenge.samples.first { $0.status == .waiting }!, service: MockChallengeService(),
                           tournaments: AppServices.preview.tournaments)
    }
    .environment(HostNavigator())
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack {
        ChallengeLobbyView(challenge: Challenge.samples.first { $0.status == .waiting }!, service: MockChallengeService(),
                           tournaments: AppServices.preview.tournaments)
    }
    .environment(HostNavigator())
    .preferredColorScheme(.dark)
}
