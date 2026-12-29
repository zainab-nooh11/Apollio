//
//  DeleteAccountView.swift
//  Apollio
//
//  Created by Zahra on 03/12/2026.
//

import SwiftUI

struct DeleteAccountView: View {
    @State private var viewModel: DeleteAccountViewModel
    @FocusState private var isPasswordFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(viewModel: DeleteAccountViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Confirm your password"))
                        .font(.appLargeTitle)
                        .foregroundStyle(Color.appTextPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(L("Enter your password to permanently delete your account."))
                        .font(.appSubheadline)
                        .foregroundStyle(Color.appTextPrimary)
                }

                AppCard {
                    AppTextField(
                        title: L("Password"),
                        placeholder: L("Enter password"),
                        text: $viewModel.password,
                        isSecure: true,
                        errorMessage: viewModel.passwordError
                    )
                    .focused($isPasswordFocused)
                    .submitLabel(.go)
                    .onSubmit(submit)
                    .onChange(of: viewModel.password) { viewModel.passwordError = nil }
                }

                if let authError = viewModel.authError {
                    ErrorBanner(message: authError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.small) {
                DestructiveButton(title: L("Delete account"), isLoading: viewModel.isLoading, action: submit)
                SecondaryButton(title: L("Cancel")) { dismiss() }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Delete Account"))
    }

    private func submit() {
        guard viewModel.validate() else {
            isPasswordFocused = true
            return
        }
        isPasswordFocused = false
        Task { await viewModel.deleteAccount() }
    }
}

/// Red filled capsule for dangerous actions (the team's PrimaryButton is blue).
private struct DestructiveButton: View {
    let title: String
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(L(title)).font(.appHeadline).opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(Color.appPrimaryButtonText) }
            }
            .foregroundStyle(Color.appPrimaryButtonText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color.appError))
        }
        .disabled(isLoading)
    }
}

#Preview("Delete account") {
    NavigationStack {
        DeleteAccountView(viewModel: .init(authService: MockAdminAuthService(), onDeleted: {}))
    }
}

#Preview("Delete account – Dark") {
    NavigationStack {
        DeleteAccountView(viewModel: .init(authService: MockAdminAuthService(), onDeleted: {}))
    }
    .preferredColorScheme(.dark)
}
