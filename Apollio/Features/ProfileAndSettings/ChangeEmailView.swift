//
//  ChangeEmailView.swift
//  Apollio
//
//  Created by Zahra on 30/12/2026.
//
//  Same layout as ChangePasswordView, but for the login email. The new address gets a
//  verification link, and the email changes after the person taps it.
//

import SwiftUI

struct ChangeEmailView: View {
    @State private var viewModel: ChangeEmailViewModel
    @FocusState private var focusedField: ChangeEmailViewModel.Field?
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ChangeEmailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(title: L("Choose a new email"))

                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(
                            title: L("Current password"),
                            placeholder: L("Enter current password"),
                            text: $viewModel.currentPassword,
                            isSecure: true,
                            errorMessage: viewModel.passwordError
                        )
                        .focused($focusedField, equals: .password)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .newEmail }
                        .onChange(of: viewModel.currentPassword) { viewModel.passwordError = nil }

                        AppTextField(
                            title: L("New email"),
                            placeholder: L("Enter new email"),
                            text: $viewModel.newEmail,
                            errorMessage: viewModel.newEmailError,
                            keyboard: .emailAddress
                        )
                        .textContentType(.emailAddress)
                        .focused($focusedField, equals: .newEmail)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .confirm }
                        .onChange(of: viewModel.newEmail) { viewModel.newEmailError = nil }

                        AppTextField(
                            title: L("Confirm new email"),
                            placeholder: L("Re-enter new email"),
                            text: $viewModel.confirmEmail,
                            errorMessage: viewModel.confirmError,
                            keyboard: .emailAddress
                        )
                        .textContentType(.emailAddress)
                        .focused($focusedField, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit(submit)
                        .onChange(of: viewModel.confirmEmail) { viewModel.confirmError = nil }
                    }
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
            PrimaryButton(title: L("Send verification link"), isLoading: viewModel.isLoading, action: submit)
                .padding(.horizontal, AppSpacing.medium)
                .padding(.bottom, AppSpacing.small)
                .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Change Email"))
        .alert(L("Check your new email"), isPresented: $viewModel.didSucceed) {
            Button(L("OK")) { dismiss() }
        } message: {
            Text("\(L("We sent a link to")) \(viewModel.sentTo). \(L("Tap it to finish changing your email. Until then, keep logging in with your old email."))")
        }
    }

    private func submit() {
        if let invalid = viewModel.validate() {
            focusedField = invalid
            return
        }
        focusedField = nil
        Task { await viewModel.submit() }
    }
}

#Preview("Change email") {
    NavigationStack {
        ChangeEmailView(viewModel: .init(service: MockEmailChangeService(), currentEmail: "admin@apollio.com"))
    }
}
