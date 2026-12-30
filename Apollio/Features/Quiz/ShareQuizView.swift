//
//  ShareQuizView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI
import UIKit

/// Share Your Quiz (Figma: ShareYourQuiz). Shows the quiz code, copies it,
/// shares it with the system share sheet, and hosts a challenge with the quiz.
struct ShareQuizView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session
    @Environment(HostNavigator.self) private var navigator
    @Environment(\.selectTab) private var selectTab

    @State private var viewModel: ShareQuizViewModel
    @State private var isStarting = false
    /// Optional: a screen can handle Host a challenge itself. Otherwise it opens
    /// Challenge Settings on the Home tab (Zainab's Feature 2).
    let onHostChallenge: ((Quiz) -> Void)?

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
        .loadingOverlay(isStarting, message: quizText("Starting your challenge…", "جارٍ بدء التحدي…"))
        .appToast("Code copied", isPresented: $viewModel.showsCopiedToast)
        .appScreenBackground()
        .appNavigationBar(L("Share Your Quiz"))
        .task { await viewModel.load() }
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

                Text(quizText("Friends can enter this code in Create Quiz → Open a Shared Quiz.",
                              "يمكن لأصدقائك إدخال هذا الرمز في إنشاء اختبار ← فتح اختبار مُشارك."))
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

            SecondaryButton(title: L("Host a challenge"), isEnabled: viewModel.code != nil && !isStarting) {
                hostChallenge()
            }
        }
    }

    private func hostChallenge() {
        if let onHostChallenge {
            onHostChallenge(viewModel.quiz)
            return
        }
        isStarting = true
        Task {
            await QuizHosting.startChallenge(with: viewModel.quiz, services: services, host: session.currentUser,
                                             navigator: navigator, selectTab: selectTab)
            isStarting = false
        }
    }
}

#Preview {
    NavigationStack {
        ShareQuizView(quiz: Quiz.samples[0], quizService: MockQuizService())
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
