//
//  PlayRecordRow.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import SwiftUI

/// One finished challenge: name, correct answers and date, then the place and XP.
/// Used in Recent Plays (Home and Profile) and Challenge History.
struct PlayRecordRow: View {
    let play: PlayRecord

    var body: some View {
        HStack(spacing: AppSpacing.small + 4) {
            VStack(alignment: .leading, spacing: 4) {
                Text(play.name)
                    .font(.appHeadline)
                    .foregroundStyle(Color.appTextPrimary)
                    .lineLimit(2)
                Text(L("\(play.correctCount) of \(play.questionCount) correct · \(play.playedAt.formatted(.dateTime.day().month()))"))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextSecondary)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 4) {
                Text(L("#\(play.rank) of \(play.playerCount)"))
                    .font(.appSubheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.appTextPrimary)
                Text(L("+\(play.xpEarned) XP"))
                    .font(.appFootnote.weight(.medium).monospacedDigit())
                    .foregroundStyle(Color.brandBlueText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(play.name). Place \(play.rank) of \(play.playerCount). \(play.correctCount) of \(play.questionCount) correct. \(play.xpEarned) XP. \(play.playedAt.formatted(date: .long, time: .omitted))")
    }
}

/// A card of plays separated by lines.
struct PlayRecordCard: View {
    let plays: [PlayRecord]

    var body: some View {
        AppCard {
            VStack(spacing: AppSpacing.small + 4) {
                ForEach(plays) { play in
                    PlayRecordRow(play: play)
                    if play.id != plays.last?.id { Divider() }
                }
            }
        }
    }
}

#Preview {
    PlayRecordCard(plays: PlayRecord.samples).padding().appScreenBackground()
}
