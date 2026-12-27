//
//  ReportOnLongPress.swift
//  Apollio
//
//  Created by Zahra on 22/12/2026.
//

import SwiftUI

/// What is being reported.
struct ReportTarget {
    let kind: ReportTargetKind
    let id: String
    /// For a question: the quiz it belongs to.
    var quizID: String? = nil
    /// Shown in the admin's Reports list.
    let title: String
}

extension View {
    /// Hold for 1 second → choose a reason → the report is sent to the admins.
    func reportOnLongPress(_ target: ReportTarget, service: any ReportSubmissionService, isEnabled: Bool = true) -> some View {
        modifier(ReportOnLongPressModifier(target: target, service: service, isEnabled: isEnabled))
    }
}

private struct ReportOnLongPressModifier: ViewModifier {
    let target: ReportTarget
    let service: any ReportSubmissionService
    let isEnabled: Bool

    @GestureState private var isHolding = false
    @State private var isAskingFirst = false
    @State private var isChoosingReason = false
    @State private var isShowingThanks = false
    @State private var errorMessage: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content
                // Shrinks a little while the finger is held, so the player sees that something is happening.
                .scaleEffect(isHolding ? 0.97 : 1)
                .animation(.easeOut(duration: 0.2), value: isHolding)
                .highPriorityGesture(
                    LongPressGesture(minimumDuration: 1)
                        .updating($isHolding) { pressing, state, _ in state = pressing }
                        .onEnded { _ in isAskingFirst = true }
                )
                // A small tap on the phone when the sheet opens.
                .sensoryFeedback(.impact, trigger: isAskingFirst) { _, isOpen in isOpen }
                .accessibilityAction(named: "Report") { isAskingFirst = true }
                // First ask if the player really wants to report. Only "Report" opens the reasons.
                .alert(L("Report this?"), isPresented: $isAskingFirst) {
                    Button(L("Cancel"), role: .cancel) {}
                    Button(L("Report")) { isChoosingReason = true }
                } message: {
                    Text(L("Do you want to report it to the admins?"))
                }
                .sheet(isPresented: $isChoosingReason) {
                    ReportReasonSheet(kind: target.kind == .user ? .player : .content) { reason in
                        Task { await send(reason) }
                    }
                }
                .alert("Thanks, your report was sent", isPresented: $isShowingThanks) {
                    Button("OK") {}
                } message: {
                    Text("The admins will look at it.")
                }
                .alert("Couldn't send your report", isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )) {
                    Button("OK") {}
                } message: {
                    Text(errorMessage ?? "")
                }
        } else {
            content
        }
    }

    private func send(_ reason: String) async {
        do {
            try await service.submitReport(
                targetKind: target.kind,
                targetID: target.id,
                quizID: target.quizID,
                title: target.title,
                reason: reason
            )
            // Wait for the sheet to finish closing before the thank-you message shows.
            try? await Task.sleep(for: .milliseconds(400))
            isShowingThanks = true
        } catch {
            try? await Task.sleep(for: .milliseconds(400))
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
        }
    }
}

// MARK: - Preview: hold the card for 1 second

#Preview("Hold to report") {
    VStack(spacing: 24) {
        Text("Hold a card for 1 second")
            .font(.appFootnote)
            .foregroundStyle(Color.appTextSecondary)

        AppCard {
            Text("Bahrain Landmarks (quiz)")
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
        }
        .reportOnLongPress(
            ReportTarget(kind: .quiz, id: "q1", title: "Bahrain Landmarks"),
            service: MockAdminContentService.shared
        )

        AppCard {
            Text("Noor H. (player)")
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
        }
        .reportOnLongPress(
            ReportTarget(kind: .user, id: "u3", title: "Noor H."),
            service: MockAdminContentService.shared
        )
    }
    .padding()
    .appScreenBackground()
}
