//
//  SettingsPublishView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct SettingsPublishView: View {
    @Bindable var draft: QuizDraft

    @State private var isPublishing = false
    @State private var showPublished = false

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    eyebrow: "QUIZ CREATOR",
                    title: "Settings & publish",
                    subtitle: "Final review · Step 4 of 4"
                )

                QuizStepProgress(step: 4)

                summaryCard

                togglesCard
            }
            .opacity(isPublishing ? 0.4 : 1)
            .disabled(isPublishing)
        }
        .overlay {
            if isPublishing {
                publishingOverlay
            }
        }
        .safeAreaInset(edge: .bottom) {
            actionButtons
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.small)
                .padding(.bottom, AppSpacing.small)
                .frame(maxWidth: AppLayout.maxFormWidth)
                .frame(maxWidth: .infinity)
        }
        .appScreenBackground()
        .appNavigationBar("Create Custom Quiz")
        .alert("Quiz published", isPresented: $showPublished) {
            Button("OK") { }
        } message: {
            Text("Your quiz is ready. Saving it online will be added later.")
        }
    }

    // MARK: Cards

    private var summaryCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                SummaryField(title: "Visibility", value: draft.visibility)
                SummaryField(title: "Time per question", value: draft.timeText)
            }
        }
    }

    private var togglesCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Toggle(isOn: $draft.shuffleQuestions) {
                    toggleLabel(title: "Shuffle questions", subtitle: "Change order each play")
                }

                Toggle(isOn: $draft.shuffleAnswers) {
                    toggleLabel(title: "Shuffle answers", subtitle: "Change answer order")
                }
            }
        }
    }

    private func toggleLabel(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.appSubheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
            Text(subtitle)
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
        }
    }

    // MARK: Publishing

    private var publishingOverlay: some View {
        VStack(spacing: AppSpacing.small) {
            ProgressView()
            Text("Publishing your quiz...")
                .font(.appSubheadline)
                .foregroundStyle(Color.appTextPrimary)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: "Publish quiz", isEnabled: !isPublishing) {
                publish()
            }

            SecondaryButton(title: "Save as draft", isEnabled: !isPublishing) {
                // Later: save the quiz as a draft.
            }
        }
    }

    private func publish() {
        isPublishing = true
        Task {
            // Pretend to publish. Later this will call the real service.
            try? await Task.sleep(for: .seconds(2))
            isPublishing = false
            showPublished = true
        }
    }
}

/// Read-only labelled value that looks like a form field.
private struct SummaryField: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)

            Text(value)
                .font(.appBody)
                .foregroundStyle(Color.appTextPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.field)
                        .strokeBorder(Color.appBorder.opacity(0.6), lineWidth: 1)
                )
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        SettingsPublishView(draft: QuizDraft.sample)
    }
}
