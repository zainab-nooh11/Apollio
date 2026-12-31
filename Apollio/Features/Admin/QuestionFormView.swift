//
//  QuestionFormView.swift
//  Apollio
//
//  Created by Zahra on 08/12/2026.
//

import SwiftUI

struct QuestionFormView: View {
    @State private var viewModel: QuestionFormViewModel
    @FocusState private var focusedField: Int?
    @Environment(\.dismiss) private var dismiss

    init(viewModel: QuestionFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text(L("Write your question"))
                    .font(.appLargeTitle)
                    .foregroundStyle(Color.appTextPrimary)
                    .accessibilityAddTraits(.isHeader)

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load this question. Go back and try again."))
                }

                AppCard {
                    VStack(spacing: AppSpacing.medium) {
                        AppTextField(
                            title: L("Question"),
                            placeholder: L("Write Question"),
                            text: $viewModel.questionText,
                            errorMessage: viewModel.questionError,
                            autocapitalization: .sentences
                        )
                        .focused($focusedField, equals: -1)
                        .onChange(of: viewModel.questionText) { viewModel.questionError = nil }

                        ForEach(viewModel.options.indices, id: \.self) { index in
                            AppTextField(
                                title: L("Option \(QuestionFormViewModel.letter(index))"),
                                placeholder: L("Option \(index + 1)"),
                                text: $viewModel.options[index],
                                errorMessage: viewModel.optionErrors.indices.contains(index) ? viewModel.optionErrors[index] : nil,
                                autocapitalization: .sentences
                            )
                            .focused($focusedField, equals: index)
                            .onChange(of: viewModel.options[index]) {
                                if viewModel.optionErrors.indices.contains(index) { viewModel.optionErrors[index] = nil }
                            }
                        }
                    }
                }

                correctOptionPicker

                if let saveError = viewModel.saveError {
                    ErrorBanner(message: saveError)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.small) {
                PrimaryButton(title: viewModel.saveButtonTitle, isLoading: viewModel.isSaving) {
                    focusedField = nil
                    Task { await viewModel.save() }
                }
                SecondaryButton(title: L("Add another option"), isEnabled: viewModel.canAddOption) {
                    viewModel.addOption()
                    focusedField = viewModel.options.count - 1
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .padding(.bottom, AppSpacing.small)
            .readableContentWidth()
        }
        .appScreenBackground()
        .appNavigationBar(viewModel.screenTitle)
        .task { await viewModel.load() }
        .onChange(of: viewModel.didSave) { _, saved in
            if saved { dismiss() }
        }
    }

    /// "Choose the correct option  B  >" (Figma: the white row with the A / B / C / D popup).
    private var correctOptionPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Menu {
                ForEach(viewModel.options.indices, id: \.self) { index in
                    Button {
                        viewModel.correctIndex = index
                        viewModel.correctError = nil
                    } label: {
                        if viewModel.correctIndex == index {
                            Label(QuestionFormViewModel.letter(index), systemImage: "checkmark")
                        } else {
                            Text(QuestionFormViewModel.letter(index))
                        }
                    }
                }
            } label: {
                HStack {
                    Text(L("Choose the correct option"))
                        .font(.appSubheadline.weight(.semibold))
                        .foregroundStyle(Color.appTextPrimary)
                    Spacer()
                    if let letter = viewModel.correctLetter {
                        Text(letter)
                            .font(.appSubheadline)
                            .foregroundStyle(Color.appTextPrimary)
                    }
                    Image(systemName: "chevron.right")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Color.appTextSecondary)
                }
                .padding(.horizontal, AppSpacing.medium)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 22).fill(Color.appSurface))
                .overlay(
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(viewModel.correctError == nil ? Color.clear : Color.appError, lineWidth: 1)
                )
                .appCardShadow()
            }
            .accessibilityLabel(L("Choose the correct option"))
            .accessibilityValue(viewModel.correctLetter ?? "None chosen")

            if let correctError = viewModel.correctError {
                Text(L(correctError))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.appError)
                    .padding(.leading, AppSpacing.medium)
            }
        }
    }
}

#Preview("Add question") {
    NavigationStack {
        QuestionFormView(viewModel: .init(quizID: "q1", questionID: nil, service: MockAdminContentService()))
    }
}

#Preview("Edit question – Dark") {
    NavigationStack {
        QuestionFormView(viewModel: .init(quizID: "q1", questionID: "q1-1", service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
