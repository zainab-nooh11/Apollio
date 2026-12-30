//
//  AppLinkButton.swift
//  Apollio
//
//  Created by Zainab Nooh on 02/12/2026.
//

import SwiftUI

/// Small underlined text button (Figma: "Forgot Password?", "Login as Administrator").
/// Pass a prefix for the "Don't have an account? Sign Up" style, where only the title is underlined.
struct AppLinkButton: View {
    var prefix: String? = nil
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 44)          // Apple's minimum tap target
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var label: Text {
        if let prefix {
            Text("\(prefix) \(Text(LocalizedStringKey(title)).underline())")
        } else {
            Text(LocalizedStringKey(title)).underline()
        }
    }
}

#Preview {
    VStack {
        AppLinkButton(title: "Forgot Password?") {}
        AppLinkButton(prefix: L("Don’t have an account?"), title: "Sign Up") {}
    }
    .padding()
    .appScreenBackground()
}
