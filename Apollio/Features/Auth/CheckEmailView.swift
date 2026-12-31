//
//  CheckEmailView.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import SwiftUI

/// Confirmation after a reset link is sent, with resend (Figma: CheckEmail + "Email resent" toast).
struct CheckEmailView: View {
    @State private var viewModel: CheckEmailViewModel
    private let onBackToLogin: () -> Void

    init(email: String,
         sendReset: @escaping (String) async throws -> Void,
         onBackToLogin: @escaping () -> Void = {}) {
        _viewModel = State(initialValue: CheckEmailViewModel(email: email, sendReset: sendReset))
        self.onBackToLogin = onBackToLogin
    }

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth,
                           regularMaxHeight: AppLayout.maxRegularContentHeight) {
            VStack(spacing: AppSpacing.large) {
                Spacer(minLength: 0)

                message

                VStack(spacing: AppSpacing.small) {
                    if let resendError = viewModel.resendError {
                        ErrorBanner(message: resendError)
                            .padding(.bottom, AppSpacing.small)
                            .transition(.opacity)
                    }

                    resendButton

                    AppLinkButton(title: L("Back to login"), action: onBackToLogin)
                }

                Spacer(minLength: 0)
            }
            .animation(.easeOut(duration: 0.2), value: viewModel.resendError)
        }
        .appScreenBackground()
        .appNavigationBar(L("Check Email"))
        .appToast("Email resent", isPresented: $viewModel.showsResentToast)
    }

    private var message: some View {
        VStack(spacing: AppSpacing.medium) {
            Image(systemName: "envelope.badge")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(Color.brandBlueText)
                .frame(width: 96, height: 96)
                .background(Circle().fill(Color.appSurface))
                .appCardShadow()
                .accessibilityHidden(true)

            Text(L("Check your email"))
                .font(.appLargeTitle)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(L("We've sent a password reset link to\n**\(viewModel.email)**"))
                .font(.appBody)
                .foregroundStyle(Color.appTextPrimary)

            Text(L("Didn't get it? Check your spam folder or resend the email."))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Redraws once a second so the countdown stays current.
    private var resendButton: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let seconds = viewModel.secondsUntilResend(at: context.date)
            PrimaryButton(
                title: seconds > 0 ? L("Resend email in \(seconds)s") : L("Resend email"),
                isLoading: viewModel.isResending,
                isEnabled: seconds == 0
            ) {
                Task { await viewModel.resend() }
            }
        }
    }
}

#Preview("Light") {
    NavigationStack { CheckEmailView(email: "alex@gmail.com", sendReset: { _ in }) }.preferredColorScheme(.light)
}
#Preview("Dark") {
    NavigationStack { CheckEmailView(email: "alex@gmail.com", sendReset: { _ in }) }.preferredColorScheme(.dark)
}
