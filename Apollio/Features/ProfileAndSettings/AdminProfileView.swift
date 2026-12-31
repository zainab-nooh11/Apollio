//
//  AdminProfileView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

struct AdminProfileView: View {
    @State private var viewModel: AdminProfileViewModel
    @State private var isShowingPictureSheet = false
    @Environment(\.dismiss) private var dismiss

    init(viewModel: AdminProfileViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: L("ADMIN"), title: viewModel.savedProfile?.fullName ?? L("Profile"))

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load your profile. Go back and try again."))
                }

                // Picture + name card
                AppCard {
                    HStack(spacing: 14) {
                        Button { isShowingPictureSheet = true } label: {
                            ZStack(alignment: .bottomTrailing) {
                                AdminAvatarView(data: viewModel.avatarData, size: 80)
                                Image(systemName: "camera")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.appPrimaryButton)
                                    .padding(6)
                                    .background(Circle().fill(Color.appSurface))
                                    .overlay(Circle().stroke(Color.appBorder, lineWidth: 1))
                                    .offset(x: 4, y: 4)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L("Change profile picture"))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(viewModel.savedProfile?.fullName ?? L("Admin"))
                                .font(.appHeadline)
                                .foregroundStyle(Color.appTextPrimary)
                            Text("@\(viewModel.savedProfile?.username ?? "admin")")
                                .font(.appFootnote)
                                .foregroundStyle(Color.appTextPrimary)
                        }

                        Spacer(minLength: 0)
                    }
                }

                // Edit form
                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(
                            title: L("Full name"),
                            placeholder: L("Enter your full name"),
                            text: $viewModel.fullName,
                            errorMessage: viewModel.fullNameError,
                            autocapitalization: .words
                        )
                        .onChange(of: viewModel.fullName) { viewModel.fullNameError = nil }

                        AppTextField(
                            title: L("Username"),
                            placeholder: L("@username"),
                            text: $viewModel.username,
                            errorMessage: viewModel.usernameError
                        )
                        .onChange(of: viewModel.username) { viewModel.usernameError = nil }
                    }
                }

                if let saveError = viewModel.saveError {
                    ErrorBanner(message: saveError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: L("Save changes"), isLoading: viewModel.isSaving) {
                Task { await viewModel.save() }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Profile"))
        .task { await viewModel.load() }
        .sheet(isPresented: $isShowingPictureSheet) {
            ChangeProfilePictureSheet { data in
                viewModel.avatarData = data
            }
        }
        .alert(L("Profile saved"), isPresented: $viewModel.didSave) {
            Button(L("OK")) { dismiss() }
        } message: {
            Text(L("Your changes were saved."))
        }
    }
}

/// The profile picture, or the person icon when there is none.
struct AdminAvatarView: View {
    let data: Data?
    var size: CGFloat = 56

    var body: some View {
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(.rect(cornerRadius: size >= 80 ? 28 : AppRadius.field))
                .accessibilityHidden(true)
        } else {
            AdminIconTile(systemImage: "person", size: size)
        }
    }
}

#Preview("Profile") {
    NavigationStack {
        AdminProfileView(viewModel: .init(service: MockAdminSettingsService()))
    }
}

#Preview("Profile – Dark") {
    NavigationStack {
        AdminProfileView(viewModel: .init(service: MockAdminSettingsService()))
    }
    .preferredColorScheme(.dark)
}
