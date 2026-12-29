//
//  ShareQuizView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI
import UIKit

/// Share Your Quiz (Figma: ShareYourQuiz). Shows the quiz code, copies it,
/// and shares it with the system share sheet.
struct ShareQuizView: View {
    @State private var viewModel: ShareQuizViewModel
    /// Hosting a challenge belongs to Zainab's Feature 2. When it's ready, pass a closure
    /// that opens it with this quiz. Until then the button says it's coming soon.
    let onHostChallenge: ((Quiz) -> Void)?

    @State private var showsHostComingSoon = false

    init(quiz: Quiz, quizService: any QuizService, onHostChallenge: ((Quiz) -> Void)? = nil) {
        _viewModel = State(initialValue: ShareQuizViewModel(quiz: quiz, quizService: quizService))
        self.onHostChallenge = onHostChallenge
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: viewModel.quiz.title,
                    subtitle: viewModel.detailsText
                )

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message)
                }

                codeCard
            }
        }
        .safeAreaInset(edge: .bottom) {
            actionButtons
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.small)
                .padding(.bottom, AppSpacing.small)
                .frame(maxWidth: AppLayout.maxFormWidth)
                .frame(maxWidth: .infinity)
        }
        .appToast("Code copied", isPresented: $viewModel.showsCopiedToast)
        .appScreenBackground()
        .appNavigationBar(L("Share Your Quiz"))
        .task { await viewModel.load() }
        .alert(L("Coming soon"), isPresented: $showsHostComingSoon) {
            Button(L("OK")) { }
        } message: {
            Text(L("Hosting a challenge from here will be added soon."))
        }
    }

    // MARK: Code card

    private var codeCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(L("Quiz code"))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.appTextPrimary)

                HStack {
                    if viewModel.isLoading {
                        ProgressView()
                    } else {
                        Text(viewModel.code ?? "—")
                            .font(.appBody.weight(.semibold))
                            .foregroundStyle(Color.appTextPrimary)
                            .monospaced()
                            .textSelection(.enabled)
                    }
                    Spacer()
                    if viewModel.code != nil {
                        Button {
                            copyCode()
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .foregroundStyle(Color.brandBlueText)
                        }
                        .accessibilityLabel(L("Copy code"))
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.field)
                        .strokeBorder(Color.appBorder.opacity(0.6), lineWidth: 1)
                )

                Text(L("Friends can enter this code to open your quiz."))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
        }
    }

    private func copyCode() {
        guard let code = viewModel.code else { return }
        UIPasteboard.general.string = code
        viewModel.showsCopiedToast = true
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            // The system share sheet (Messages, WhatsApp, Mail…).
            ShareLink(item: viewModel.shareMessage) {
                Text(L("Share via…"))
                    .font(.appHeadline)
                    .foregroundStyle(viewModel.code == nil ? Color.appDisabledButtonText : Color.appPrimaryButtonText)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().fill(viewModel.code == nil ? Color.appDisabledButton : Color.appPrimaryButton))
                    .appButtonShadow()
            }
            .buttonStyle(.appUnfaded)
            .disabled(viewModel.code == nil)

            SecondaryButton(title: L("Host a challenge"), isEnabled: viewModel.code != nil) {
                if let onHostChallenge {
                    onHostChallenge(viewModel.quiz)
                } else {
                    showsHostComingSoon = true
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        ShareQuizView(quiz: Quiz.samples[0], quizService: MockQuizService())
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
