//
//  CategoryFormView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import SwiftUI

struct CategoryFormView: View {
    @State private var viewModel: CategoryFormViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: CategoryFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load this category. Go back and try again."))
                }

                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(
                            title: L("Name"),
                            placeholder: L("Enter name of category"),
                            text: $viewModel.name,
                            errorMessage: viewModel.nameError,
                            autocapitalization: .words
                        )
                        .onChange(of: viewModel.name) { viewModel.nameError = nil }

                        AppTextField(
                            title: L("Description"),
                            placeholder: L("Enter description"),
                            text: $viewModel.descriptionText,
                            autocapitalization: .sentences
                        )
                    }
                }

                AppCard {
                    Toggle(L("Visible to creators"), isOn: $viewModel.isVisibleToCreators)
                        .font(.appBody)
                        .foregroundStyle(Color.appTextPrimary)
                        .tint(Color.brandGreen)
                }

                if viewModel.isEditing, let category = viewModel.category {
                    usageSection(for: category)
                }

                if let actionError = viewModel.actionError {
                    ErrorBanner(message: actionError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if !viewModel.isEditing {
                saveButton
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.bottom, AppSpacing.small)
                    .readableContentWidth()
            }
        }
        .appScreenBackground()
        .appNavigationBar(viewModel.screenTitle)
        .task { await viewModel.load() }
        .confirmationDialog(L("Delete this category?"), isPresented: $viewModel.isConfirmingDelete, titleVisibility: .visible) {
            Button(L("Delete Category"), role: .destructive) {
                Task { await viewModel.deleteCategory() }
            }
        } message: {
            Text(L(viewModel.deleteNote))
        }
        .onChange(of: viewModel.didFinish) { _, finished in
            if finished { dismiss() }
        }
    }

    // MARK: Pieces

    private var saveButton: some View {
        PrimaryButton(title: L("Save Changes"), isLoading: viewModel.isWorking) {
            Task { await viewModel.save() }
        }
    }

    /// Edit mode only: how many quizzes and live challenges use this category, plus the delete button.
    @ViewBuilder
    private func usageSection(for category: ManagedCategory) -> some View {
        AdminSectionTitle(L("Usage"))
            .padding(.top, AppSpacing.small)

        AdminListCard {
            AdminInfoRow(title: L("Quizzes"), value: category.quizCount.formatted())
            AdminRowDivider()
            AdminInfoRow(title: L("Live Challenges"), value: category.liveChallengeCount.formatted())
        }

        VStack(spacing: AppSpacing.small) {
            saveButton

            AdminDangerButton(title: L("Delete Category")) {
                viewModel.isConfirmingDelete = true
            }

            Text(L(viewModel.deleteNote))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.medium)
        }
        .padding(.top, AppSpacing.small)
    }
}

#Preview("Add category") {
    NavigationStack {
        CategoryFormView(viewModel: .init(categoryID: nil, service: MockAdminContentService()))
    }
}

#Preview("Edit category – Dark") {
    NavigationStack {
        CategoryFormView(viewModel: .init(categoryID: "cat4", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
