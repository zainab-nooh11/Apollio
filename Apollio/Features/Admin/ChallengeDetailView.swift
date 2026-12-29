//
//  ChallengeDetailView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

struct ChallengeDetailView: View {
    @State private var viewModel: ChallengeDetailViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ChallengeDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                if let challenge = viewModel.challenge {
                    details(for: challenge)
                } else if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load this challenge. Go back and try again."))
                } else {
                    ProgressView().padding(.top, AppSpacing.extraLarge)
                }

                if let actionError = viewModel.actionError {
                    ErrorBanner(message: actionError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Challenge Details"))
        .task { await viewModel.load() }
        .confirmationDialog(L("Delete this challenge?"), isPresented: $viewModel.isConfirmingDelete, titleVisibility: .visible) {
            Button(L("Delete Challenge"), role: .destructive) {
                Task { await viewModel.deleteChallenge() }
            }
        } message: {
            Text(L("The challenge is deleted for all its players. The quiz stays in the library."))
        }
        .onChange(of: viewModel.didDelete) { _, deleted in
            if deleted { dismiss() }
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func details(for challenge: ManagedChallenge) -> some View {
        // Header card: icon, name, host, state
        AppCard {
            HStack(spacing: 12) {
                AdminIconTile(systemImage: "trophy", size: 72)

                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.name)
                        .font(.appHeadline)
                        .foregroundStyle(Color.appTextPrimary)
                    Text("\(L("Hosted by")) \(challenge.hostName)")
                        .font(.appFootnote)
                        .foregroundStyle(Color.appTextPrimary)
                }

                Spacer(minLength: AppSpacing.small)

                AdminStatusText(
                    title: challenge.state.title,
                    color: challenge.state == .reported ? Color.appError
                        : (challenge.state == .live ? Color.brandBlueText : Color.appTextSecondary)
                )
            }
        }

        AdminListCard {
            // "Quiz used" opens that quiz's details.
            NavigationLink(value: QuizDetailRoute(quizID: challenge.quizID)) {
                AdminInfoRow(title: L("Quiz used"), subtitle: challenge.quizTitle, showsChevron: true)
            }
            .buttonStyle(.plain)

            AdminRowDivider()
            AdminInfoRow(
                title: L("Visibility"),
                value: challenge.visibility.title,
                valueColor: challenge.visibility == .publicChallenge ? Color.brandGreen : Color.brandGold
            )
            AdminRowDivider()
            AdminInfoRow(title: L("Join code"), value: challenge.joinCode)
            AdminRowDivider()
            AdminInfoRow(title: L("Players"), value: challenge.players.formatted())
        }

        VStack(spacing: AppSpacing.small) {
            AdminDangerButton(title: L("Delete Challenge"), isLoading: viewModel.isWorking) {
                viewModel.isConfirmingDelete = true
            }

            Text(L("The quiz stays in the library"))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
        }
    }
}

#Preview("Challenge detail") {
    NavigationStack {
        ChallengeDetailView(viewModel: .init(challengeID: "c4", service: MockAdminContentService()))
    }
}

#Preview("Challenge detail – Dark") {
    NavigationStack {
        ChallengeDetailView(viewModel: .init(challengeID: "c4", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
