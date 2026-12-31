//
//  ReportOnLongPress.swift
//  Apollio
//
//  Created by Zahra on 22/12/2026.
//

import SwiftUI
import UIKit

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
    /// On a Button, don't set a `buttonStyle`: this sets a plain one that ignores the release after a hold.
    func reportOnLongPress(_ target: ReportTarget, service: any ReportSubmissionService, isEnabled: Bool = true) -> some View {
        modifier(ReportOnLongPressModifier(target: target, service: service, isEnabled: isEnabled))
    }
}

private struct ReportOnLongPressModifier: ViewModifier {
    let target: ReportTarget
    let service: any ReportSubmissionService
    let isEnabled: Bool

    @State private var isHolding = false
    @State private var hold = HoldState()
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
                .buttonStyle(IgnoresTapAfterHoldStyle(hold: hold))
                .gesture(HoldGesture(isHolding: $isHolding, hold: hold) { isAskingFirst = true })
                .onChange(of: isAskingFirst) { _, isOpen in
                    if !isOpen { hold.didHold = false }
                }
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
                .alert(L("Thanks, your report was sent"), isPresented: $isShowingThanks) {
                    Button(L("OK")) {}
                } message: {
                    Text(L("The admins will look at it."))
                }
                .alert(L("Couldn't send your report"), isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )) {
                    Button(L("OK")) {}
                } message: {
                    Text(L(errorMessage ?? ""))
                }
        } else {
            content.buttonStyle(.plain)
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
            errorMessage = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}

/// Remembers that the current touch became a hold. A class, so the button reads the latest value on release.
private final class HoldState {
    var didHold = false
}

/// A plain button whose action is skipped when the finger is released after a hold.
private struct IgnoresTapAfterHoldStyle: PrimitiveButtonStyle {
    let hold: HoldState

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            if !hold.didHold { configuration.trigger() }
        } label: {
            configuration.label
        }
        .buttonStyle(.plain)
    }
}

/// A 1-second hold that works together with the row's own tap and the list's scrolling.
/// SwiftUI's LongPressGesture blocks one or the other when it is added to a button in a ScrollView.
private struct HoldGesture: UIGestureRecognizerRepresentable {
    @Binding var isHolding: Bool
    let hold: HoldState
    let onHold: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> HoldRecognizer {
        let recognizer = HoldRecognizer()
        recognizer.minimumPressDuration = 1
        recognizer.delegate = context.coordinator
        recognizer.onTouch = { isDown in
            isHolding = isDown
            if isDown { hold.didHold = false }   // A new touch
        }
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: HoldRecognizer, context: Context) {
        if recognizer.state == .began {
            hold.didHold = true
            onHold()
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// Also tells when the finger goes down and up, for the shrink effect.
private final class HoldRecognizer: UILongPressGestureRecognizer {
    var onTouch: ((Bool) -> Void)?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        onTouch?(true)
    }

    /// Called when the hold ends, is cancelled or becomes a scroll.
    override func reset() {
        super.reset()
        onTouch?(false)
    }
}

// MARK: - Preview: hold the card for 1 second

#Preview("Hold to report") {
    VStack(spacing: 24) {
        Text(L("Hold a card for 1 second"))
            .font(.appFootnote)
            .foregroundStyle(Color.appTextSecondary)

        AppCard {
            Text(L("Bahrain Landmarks (quiz)"))
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
        }
        .reportOnLongPress(
            ReportTarget(kind: .quiz, id: "q1", title: L("Bahrain Landmarks")),
            service: MockAdminContentService.shared
        )

        AppCard {
            Text(L("Noor H. (player)"))
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
        }
        .reportOnLongPress(
            ReportTarget(kind: .user, id: "u3", title: L("Noor H.")),
            service: MockAdminContentService.shared
        )
    }
    .padding()
    .appScreenBackground()
}
