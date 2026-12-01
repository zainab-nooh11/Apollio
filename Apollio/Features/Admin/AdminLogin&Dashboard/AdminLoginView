//
//  Untitled.swift
//  Apollio
//
//  Created by Zahra
//

import SwiftUI

struct AdminLoginView: View {
    @State private var viewModel: AdminLoginViewModel
    @FocusState private var focusedField: AdminLoginViewModel.Field?

    private let onForgotPassword: () -> Void
    private let onLoginAsPlayer: () -> Void

    init(
        viewModel: AdminLoginViewModel,
        onForgotPassword: @escaping () -> Void = {},
        onLoginAsPlayer: @escaping () -> Void = {}
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onForgotPassword = onForgotPassword
        self.onLoginAsPlayer = onLoginAsPlayer
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header

                    // Form card
                    VStack(spacing: 18) {
                        FormField(title: "Email address", error: viewModel.emailError) {
                            TextField("Email address", text: $viewModel.email, prompt: prompt("Enter email address"))
                                .focused($focusedField, equals: .email)
                                .keyboardType(.emailAddress)
                                .textContentType(.username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.next)
                                .onSubmit { focusedField = .password }
                                .onChange(of: viewModel.email) { viewModel.emailError = nil }
                        }

                        FormField(title: "Password", error: viewModel.passwordError) {
                            SecureField("Password", text: $viewModel.password, prompt: prompt("Enter password"))
                                .focused($focusedField, equals: .password)
                                .textContentType(.password)
                                .submitLabel(.go)
                                .onSubmit(submit)
                                .onChange(of: viewModel.password) { viewModel.passwordError = nil }
                        }
                    }
                    .padding(20)
                    .cardStyle()
                    .padding(.top, 20)

                    if let authError = viewModel.authError {
                        Text(authError)
                            .font(.footnote)
                            .foregroundStyle(Theme.error)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .padding(.top, 12)
                            .accessibilityAddTraits(.isStaticText)
                    }

                    LinkButton(title: "Forgot Password?", action: onForgotPassword)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, 8)

                    Button(action: submit) {
                        ZStack {
                            Text("Login").opacity(viewModel.isLoading ? 0 : 1)
                            if viewModel.isLoading {
                                ProgressView().tint(.white)
                            }
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(viewModel.isLoading)
                    .padding(.top, 36)

                    LinkButton(title: "Login as Player", font: .callout.weight(.medium), action: onLoginAsPlayer)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .readableWidth(520)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .background { AppBackground() }
            .navigationTitle("Login")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("APOLLIO")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)

            Text("Administrator Login")
                .font(.largeTitle.bold())
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)

            Text("Continue your Apollio journey.")
                .font(.footnote)
                .padding(.top, 4)
        }
    }

    private func prompt(_ text: String) -> Text {
        Text(text).foregroundStyle(Theme.placeholder)
    }

    private func submit() {
        if let invalid = viewModel.validate() {
            focusedField = invalid
            return
        }
        focusedField = nil
        Task { await viewModel.login() }
    }
}

#Preview("Login") {
    AdminLoginView(viewModel: .init(authService: MockAdminAuthService(), onSuccess: { _ in }))
}

#Preview("Login – Dark") {
    AdminLoginView(viewModel: .init(authService: MockAdminAuthService(), onSuccess: { _ in }))
        .preferredColorScheme(.dark)
}
