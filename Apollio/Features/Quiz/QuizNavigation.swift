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
    @Entry var backToCreateQuizHome: (() -> Void)? = nil
}
