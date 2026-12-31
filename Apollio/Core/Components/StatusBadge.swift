//
//  StatusBadge.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// Pill with a dot and label (Figma: Status / Live, Draft, Waiting, Completed).
struct StatusBadge: View {
    enum Style {
        case live, draft, waiting, completed
        // Admin statuses reuse the four Figma styles.
        case active, open, reported, suspended, removed
        // Tournaments with fewer than 2 challenges left.
        case unavailable
        // Tournament progress in Discover.
        case notStarted, inProgress, finished

        var title: String {
            switch self {
            case .notStarted: L("Not started")
            case .inProgress: L("In progress")
            case .finished:   L("Finished")
            default:          L(String(describing: self).capitalized)
            }
        }

        /// Dot and tint color.
        var accent: Color {
            switch self {
            case .live, .active, .finished: .statusLive
            case .draft, .open, .notStarted: .statusDraft
            case .inProgress: .brandBlue
            case .waiting, .reported, .suspended: .statusWaiting
            case .completed, .removed, .unavailable: .statusCompleted
            }
        }

        /// Text color (darker than the dot in light mode for contrast).
        var text: Color {
            switch self {
            case .live, .active, .finished: .statusLiveText
            case .draft, .open, .notStarted: .statusDraftText
            case .inProgress: .brandBlueText
            case .waiting, .reported, .suspended: .statusWaitingText
            case .completed, .removed, .unavailable: .statusCompletedText
            }
        }
    }

    let style: Style

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(style.accent).frame(width: 6, height: 6)
            Text(style.title)
                .font(.caption.weight(.medium))
                .foregroundStyle(style.text)
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 12).fill(style.accent.opacity(0.14)))
        .accessibilityElement(children: .combine)
    }
}
