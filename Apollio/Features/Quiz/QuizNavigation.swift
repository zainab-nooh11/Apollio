//
//  QuizNavigation.swift
//  Apollio
//
//  Created by Ejlal Hashem
//

import SwiftUI

extension EnvironmentValues {
    /// Goes back to the Create Quiz home screen and closes every screen opened
    /// from it. CreateQuizHomeView sets it; Done after publishing uses it.
    /// nil when the quiz screens are opened from another tab.
    var backToCreateQuizHome: (() -> Void)? {
        get { self[BackToCreateQuizHomeKey.self] }
        set { self[BackToCreateQuizHomeKey.self] = newValue }
    }
}

/// Written out instead of using @Entry, which warns about storing a closure.
private struct BackToCreateQuizHomeKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}
