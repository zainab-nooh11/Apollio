//
//  PrimaryButton.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// Like `.plain`, but iOS doesn't fade the label when the button is disabled, so its text stays
/// readable. The label must show the disabled state itself (colour, icon or a reason).
struct UnfadedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == UnfadedButtonStyle {
    static var appUnfaded: UnfadedButtonStyle { UnfadedButtonStyle() }
}

/// Filled blue capsule button (Figma: Button / Login). Main action on a screen.
struct PrimaryButton: View {
    let title: String
    var isLoading = false
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(LocalizedStringKey(title)).font(.appHeadline).opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(Color.appPrimaryButtonText) }
            }
            .foregroundStyle(isEnabled ? Color.appPrimaryButtonText : Color.appDisabledButtonText)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                // Disabled: flat grey with readable text. Fading the whole button made its title hard to read.
                if isEnabled {
                    Capsule().fill(Color.appPrimaryButton).appButtonShadow()
                } else {
                    Capsule().fill(Color.appDisabledButton)
                        .overlay(Capsule().stroke(Color.appBorder, lineWidth: 1))
                }
            }
        }
        .buttonStyle(.appUnfaded)
        .disabled(!isEnabled || isLoading)
        .accessibilityLabel(title)
    }
}

/// Outlined capsule button (Figma: Button / Cancel). Secondary actions.
struct SecondaryButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(LocalizedStringKey(title))
                .font(.appHeadline)
                .foregroundStyle(isEnabled ? Color.brandBlueText : Color.appDisabledButtonText)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Capsule().fill(isEnabled ? Color.appSurface : Color.appDisabledButton))
                .overlay(Capsule().stroke(Color.appBorder, lineWidth: 1))
        }
        .buttonStyle(.appUnfaded)
        .disabled(!isEnabled)
    }
}
