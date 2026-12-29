//
//  EditProfileView.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import SwiftUI

/// Edit Profile (Feature 10; Figma: EditProfile and its error states; Design Document p.56):
/// change the name and username, then save or cancel.
struct EditProfileView: View {
    @State private var viewModel: EditProfileViewModel
    @State private var isNameFocused = false
    @State private var isUsernameFocused = false
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?
    @Environment(\.dismiss) private var dismiss

    init(user: AppUser, session: SessionManager) {
        _viewModel = State(initialValue: EditProfileViewModel(user: user, session: session))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                ScreenHeader(title: L("Edit your profile"))
                form

                if let message = viewModel.saveError {
                    ErrorBanner(message: message)
                        .transition(.opacity)
                }

                actions
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.medium)
            .readableContentWidth()
            .animation(.easeOut(duration: 0.2), value: viewModel.saveError)
        }
        // Tap empty space or swipe to dismiss the keyboard.
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { dismissKeyboard() }
        }
        .scrollDismissesKeyboard(.immediately)
        .appScreenBackground()
        .appNavigationBar(L("Edit Profile"))
        .navigationBarBackButtonHidden(viewModel.isSaving)
    }

    private var form: some View {
        AppCard {
            VStack(spacing: AppSpacing.medium) {
                AppTextField(title: L("Full name"), placeholder: L("Enter full name"),
                             text: $viewModel.fullName, errorMessage: viewModel.fullNameError,
                             autocapitalization: .words, isFocused: $isNameFocused)
                    .textContentType(.name)
                    .submitLabel(.next)
                    .onSubmit { isUsernameFocused = true }
                AppTextField(title: L("Username"), placeholder: L("@username"),
                             text: $viewModel.username, errorMessage: viewModel.usernameError,
                             isFocused: $isUsernameFocused)
                    .textContentType(.username)
                    .submitLabel(.done)
                    .onSubmit { Task { await save() } }
            }
            .padding(.vertical, 4)
        }
        .disabled(viewModel.isSaving)
    }

    private var actions: some View {
        VStack(spacing: AppSpacing.small + 4) {
            PrimaryButton(title: L("Save changes"), isLoading: viewModel.isSaving) {
                Task { await save() }
            }
            SecondaryButton(title: L("Cancel"), isEnabled: !viewModel.isSaving) { dismiss() }
        }
    }

    private func save() async {
        dismissKeyboard()
        switch await viewModel.save() {
        case .saved:
            toastCenter?.show("Profile updated")
            dismiss()
        case .unchanged:
            dismiss()
        case .failed:
            isNameFocused = viewModel.invalidField == .fullName
            isUsernameFocused = viewModel.invalidField == .username
        }
    }

    private func dismissKeyboard() {
        isNameFocused = false
        isUsernameFocused = false
    }
}

#Preview("Light") {
    NavigationStack {
        EditProfileView(user: AppUser(id: "player-001", fullName: "Alex Kareem", username: "alex", email: "player@apollio.com"),
                        session: .preview)
    }
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack {
        EditProfileView(user: AppUser(id: "player-001", fullName: "Alex Kareem", username: "alex", email: "player@apollio.com"),
                        session: .preview)
    }
    .preferredColorScheme(.dark)
}
