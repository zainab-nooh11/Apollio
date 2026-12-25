//
//  BadWordsView.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//
//  Figma: BadWordsList
//  Team components used: ScreenHeader, AppCard, PrimaryButton, ErrorBanner,
//  appScreenBackground, appNavigationBar.
//

import SwiftUI

struct BadWordsView: View {
    @State private var viewModel: BadWordsViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: BadWordsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: L("ADMIN"),
                    title: L("Bad Words List"),
                    subtitle: L("Write the words you want the word filter to hide and report when players write them.")
                )

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load the list. Go back and try again."))
                }

                AppCard {
                    TextEditor(text: $viewModel.text)
                        .font(.appBody)
                        .foregroundStyle(Color.appTextPrimary)
                        .scrollContentBackground(.hidden)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .frame(minHeight: 280)
                        .overlay(alignment: .topLeading) {
                            if viewModel.text.isEmpty {
                                Text(L("Write one word on each line"))
                                    .font(.appBody)
                                    .foregroundStyle(Color.appTextSecondary)
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }
                        .accessibilityLabel(L("Bad words, one word on each line"))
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
            PrimaryButton(title: L("Save Changes"), isLoading: viewModel.isSaving) {
                Task { await viewModel.save() }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(L("Bad Words"))
        .task { await viewModel.load() }
        .alert(L("List saved"), isPresented: $viewModel.didSave) {
            Button(L("OK")) { dismiss() }
        } message: {
            Text(L("The bad words list was updated."))
        }
    }
}

#Preview("Bad words") {
    NavigationStack {
        BadWordsView(viewModel: .init(service: MockAdminSettingsService()))
    }
}

#Preview("Bad words – Dark") {
    NavigationStack {
        BadWordsView(viewModel: .init(service: MockAdminSettingsService()))
    }
    .preferredColorScheme(.dark)
}
