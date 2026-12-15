//
//  ContentVisibility.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Public or private, used by quizzes and challenges (Firestore field `visibility`).
/// Not named `Visibility`, which SwiftUI already uses.
enum ContentVisibility: String, Codable, CaseIterable, Identifiable, Sendable {
    case `public`
    case `private`

    var id: Self { self }

    var title: String {
        switch self {
        case .public:  "Public"
        case .private: "Private"
        }
    }
}
