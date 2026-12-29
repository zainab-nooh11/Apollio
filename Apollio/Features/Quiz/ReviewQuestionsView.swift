//
//  ReviewQuestionsView.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

struct ReviewQuestionsView: View {
    @Environment(\.dismiss) private var dismiss

    let draft: QuizDraft
    @State private var goToSettings = false

    var body: some View {
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ScreenHeader(
                    title: L("Review questions"),
                    subtitle: draft.countText
                )

                QuizStepProgress(step: 3)

                QuizQuestionsCard(draft: draft)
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
        .appNavigationBar(L("Create Custom Quiz"))
        .navigationDestination(isPresented: $goToSettings) {
            SettingsPublishView(draft: draft)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: AppSpacing.small) {
            PrimaryButton(title: L("Next: Settings")) {
                goToSettings = true
            }

            SecondaryButton(title: L("Add another question")) {
                dismiss()
            }
        }
    }
}

#Preview {
    NavigationStack {
        ReviewQuestionsView(draft: QuizDraft.sample)
    }
    .environment(SessionManager.preview)
    .environment(AppServices.preview)
}
