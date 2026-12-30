//
//  OpenSharedQuizView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

/// Open a Shared Quiz: the place to enter a quiz code (Feature 16). Shows the
/// quiz it belongs to, and Host a challenge starts a challenge with it.
struct OpenSharedQuizView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session
    @Environment(HostNavigator.self) private var navigator
    @Environment(\.selectTab) private var selectTab

    @State private var viewModel: OpenSharedQuizViewModel
    @State private var isStarting = false

    init(quizService: any QuizService) {
        _viewModel = State(initialValue: OpenSharedQuizViewModel(quizService: quizService))
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: quizText("Open a Shared Quiz", "فتح اختبار مُشارك"),
                    subtitle: quizText("Enter the code a friend sent you.", "أدخل الرمز الذي أرسله لك صديقك.")
                )

                if let message = viewModel.errorMessage {
                    ErrorBanner(message: message)
                }

                codeCard

                if let quiz = viewModel.quiz {
                    quizCard(quiz)
                }
            }
        }
        .loadingOverlay(isStarting, message: quizText("Starting your challenge…", "جارٍ بدء التحدي…"))
        .appScreenBackground()
        .appNavigationBar(quizText("Open a Shared Quiz", "فتح اختبار مُشارك"))
    }

    // MARK: Code

    private var codeCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                AppTextField(
                    title: L("Quiz code"),
                    placeholder: "K7QM2P",
                    text: $viewModel.code,
                    autocapitalization: .characters
                )
                .submitLabel(.search)
                .onSubmit { find() }
                .onChange(of: viewModel.code) {
                    viewModel.codeDidChange()
                }

                PrimaryButton(title: quizText("Find quiz", "ابحث عن الاختبار"),
                              isLoading: viewModel.isSearching,
                              isEnabled: viewModel.canSearch) {
                    find()
                }
            }
        }
    }

    // MARK: Quiz found

    private func quizCard(_ quiz: Quiz) -> some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(quiz.title)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)

                Text("\(quiz.questionCountText) · \(quiz.difficulty.title) · \(quizText("by", "بواسطة")) \(quiz.ownerName)")
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)

                if !quiz.description.isEmpty {
                    Text(quiz.description)
                        .font(.appSubheadline)
                        .foregroundStyle(Color.appTextPrimary)
                }

                PrimaryButton(title: L("Host a challenge"), isEnabled: !isStarting) {
                    host(quiz)
                }
                .padding(.top, AppSpacing.small)
            }
        }
    }

    // MARK: Actions

    private func find() {
        guard viewModel.canSearch else { return }
        Task { await viewModel.search() }
    }

    private func host(_ quiz: Quiz) {
        isStarting = true
        Task {
            await QuizHosting.startChallenge(with: quiz, services: services, host: session.currentUser,
                                             navigator: navigator, selectTab: selectTab)
            isStarting = false
        }
    }
}

#Preview {
    NavigationStack {
        OpenSharedQuizView(quizService: MockQuizService())
    }
    .environment(HostNavigator())
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
