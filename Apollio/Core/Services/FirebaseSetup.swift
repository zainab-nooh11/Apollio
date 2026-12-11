//
//  FirebaseSetup.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseCore

/// Starts Firebase once, when the app launches (called from ApollioApp).
///
/// GoogleService-Info.plist is not in Git because the repository is public.
/// Each teammate adds the copy shared privately by Zainab to the Apollio folder.
/// Without it the app still runs, using the mock services.
enum FirebaseSetup {
    /// True once Firebase has started. Services check this before using Firebase.
    private(set) static var isConfigured = false

    static func configure() {
        guard !isConfigured else { return }
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            print("⚠️ GoogleService-Info.plist is missing: Firebase is off and the app uses mock services.")
            return
        }
        FirebaseApp.configure()
        isConfigured = true
    }
}
