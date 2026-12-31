//
//  SettingsPublishView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct SettingsPublishView: View {
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session

    @Bindable var draft: QuizDraft

    /// True while publishing, false while saving a draft (changes the loading text).
    @State private var isPublishing = false
    @State private var showPublished = false
    @State private var showDraftSaved = false
    /// True when the quiz was already published before this save (editing it).
    @State private var savedChangesOnly = false
    @State private var goToShare = false

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: L("Settings & publish"),
                    subtitle: finalReviewText
                )

                // Shows the bar and "STEP 4 OF 4" under it.
                QuizStepProgress(step: 4)

                if let error = draft.saveError {
                    ErrorBanner(message: error)
                }

                summaryCard

                togglesCard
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
        .loadingOverlay(draft.isSaving, message: isPublishing ? L("Publishing your quiz…") : L("Saving your draft…"))
        .appToast("Draft saved", isPresented: $showDraftSaved)
        .appScreenBackground()
        .appNavigationBar(draft.isEditing ? "Edit Quiz" : "Create Custom Quiz")
        .navigationDestination(isPresented: $goToShare) {
            ShareQuizView(quiz: savedQuiz, quizService: services.quizzes)
        }
        .onAppear {
            // Don't show an old error from the details screen.
            draft.saveError = nil
        }
        .alert(savedChangesOnly ? "Changes saved" : "Quiz published", isPresented: $showPublished) {
            Button(L("Share quiz")) { goToShare = true }
            Button(L("Done"), role: .cancel) {
                // Leave the creator flow and go back to where it was opened.
                draft.closeCreator?()
            }
        } message: {
            Text(L(publishedMessage))
        }
    }

    /// Subtitle under the title. The step number isn't repeated here because
    /// QuizStepProgress already shows "STEP 4 OF 4" under the bar.
    private var finalReviewText: String {
        Localizer.shared.language == .arabic ? "المراجعة النهائية" : "Final review"
    }

    /// The saved quiz, for the share screen (it loads the latest copy from Firebase itself).
    private var savedQuiz: Quiz {
        draft.makeQuiz(id: draft.quizId ?? "",
                       ownerId: session.currentUser?.id ?? "",
                       ownerName: session.currentUser?.fullName ?? "",
                       status: draft.status)
    }

    private var publishedMessage: String {
        if savedChangesOnly { return "Your published quiz has been updated." }
        switch draft.visibility {
        case .public:  return "Your quiz is live. Anyone can find and play it now."
        case .private: return "Your quiz is live. Only people with its code can open it."
        }
    }

    // MARK: Cards

    private var summaryCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                SummaryField(title: L("Visibility"), value: draft.visibility.title)
                SummaryField(title: L("Time per question"), value: draft.timeText)
            }
        }
    }

    private var togglesCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Toggle(isOn: $draft.shuffleQuestions) {
                    toggleLabel(title: L("Shuffle questions"), subtitle: L("Change order each play"))
                }

                Toggle(isOn: $draft.shuffleAnswers) {
                    toggleLabel(title: L("Shuffle answers"), subtitle: L("Change answer order"))
                }
            }
        }
    }

    private func toggleLabel(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L(title))
                .font(.appSubheadline.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
            Text(L(subtitle))
                .font(.appFootnote)
                .foregroundStyle(Color.appTextSecondary)
        }
    }

    // MARK: Buttons

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: draft.status == .published ? L("Save changes") : L("Publish quiz"),
                          isEnabled: !draft.isSaving) {
                save(publish: true)
            }

            SecondaryButton(title: L("Save as draft"), isEnabled: !draft.isSaving) {
                save(publish: false)
            }
        }
    }

    /// Saves to Firebase through the shared QuizService, then shows the result.
    private func save(publish: Bool) {
        isPublishing = publish
        savedChangesOnly = publish && draft.status == .published
        Task {
            let saved = await draft.save(publish: publish, using: services.quizzes, owner: session.currentUser)
            guard saved else { return }
            if publish {
                showPublished = true
            } else {
                showDraftSaved = true
            }
        }
    }
}

/// Read-only labelled value that looks like a form field.
private struct SummaryField: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(title))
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
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
