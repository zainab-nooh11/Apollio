//
//  ReportReasonSheet.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//

import SwiftUI

/// Which list of reasons to show.
enum ReportReasonKind {
    /// Reporting a question, a quiz or a challenge.
    case content
    /// Reporting another player.
    case player

    var reasons: [String] {
        switch self {
        case .content:
            [
                "Incorrect Information",
                "Unclear Question",
                "Outdated Information",
                "Inappropriate Content",
                "Repetitive Question",
                "Biased Content",
                "Incorrect Difficulty Level",
                "Poorly Written Answers"
            ]
        case .player:
            [
                "Cheating or unfair play",
                "Inappropriate username",
                "Inappropriate profile picture",
                "Disruptive behaviour",
                "Pretending to be another person",
                "Harassment or bullying"
            ]
        }
    }
}

struct ReportReasonSheet: View {
    let kind: ReportReasonKind
    /// Called with the chosen reason. The sheet closes by itself.
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Text(L("Choose the reason"))
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
                .padding(.vertical, AppSpacing.medium)
                .accessibilityAddTraits(.isHeader)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(kind.reasons, id: \.self) { reason in
                        Button {
                            onSelect(reason)
                            dismiss()
                        } label: {
                            Text(L(reason))
                                .font(.appBody)
                                .foregroundStyle(Color.appTextPrimary)
                                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)

                        if reason != kind.reasons.last {
                            AdminRowDivider().padding(.horizontal, -AppSpacing.medium)
                        }
                    }
                }
                .padding(.horizontal, AppSpacing.medium)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

#Preview("Reasons – question or quiz") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ReportReasonSheet(kind: .content) { _ in }
        }
}

#Preview("Reasons – player") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ReportReasonSheet(kind: .player) { _ in }
        }
}
