//
//  Theme.swift
//  Apollio
//
//  Created by Zahra
//

import SwiftUI
import UIKit

// MARK: - Colors

enum Theme {
    // Screen background
    static let gradientTop      = Color(light: 0xDAE9F2, dark: 0x0E1A23)
    static let gradientMid      = Color(light: 0xB4CFE0, dark: 0x192C3A)
    static let gradientBottom   = Color(light: 0x88B0C9, dark: 0x26414F)
    static let atmosphereBlue   = Color(light: 0x88B0C9, dark: 0x3A6A85).opacity(0.55)
    static let atmosphereSky    = Color(light: 0xDAE9F2, dark: 0x2F5870).opacity(0.55)

    // Dashboard header
    static let headerTop        = Color(light: 0x4F7D9B, dark: 0x1C3445)
    static let headerBottom     = Color(light: 0x7FA7C1, dark: 0x2D5169)

    // Surfaces
    static let card             = Color(light: 0xF6FAFD, dark: 0x1B2B36)
    static let field            = Color(light: 0xEAF1F6, dark: 0x253946)
    static let fieldBorder      = Color(light: 0xD3E1EA, dark: 0x35505F)
    static let iconTile         = Color(light: 0xE2ECF2, dark: 0x2A4252)

    // Content
    static let accent           = Color(light: 0x477C9B, dark: 0x4F88AB)
    static let link             = Color(light: 0x234C64, dark: 0x9CC9E3)
    static let placeholder      = Color(light: 0x727272, dark: 0x8E9AA3)
    static let error            = Color(light: 0xFF3B30, dark: 0xFF6961)
    static let chevron          = Color(light: 0x5C7686, dark: 0x8FA6B5)

    // Lines & shadows
    static let separator        = Color(red: 102 / 255, green: 127 / 255, blue: 144 / 255).opacity(0.2)
    static let cardShadow       = Color(red: 31 / 255, green: 61 / 255, blue: 82 / 255).opacity(0.12)
    static let buttonShadow     = Color(red: 46 / 255, green: 97 / 255, blue: 128 / 255).opacity(0.28)
}

extension Color {
    /// A color that automatically switches between light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Background

/// Blue gradient with the two soft "atmosphere" blobs from the Figma frames.
struct AppBackground: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: Theme.gradientTop, location: 0),
                        .init(color: Theme.gradientMid, location: 0.55),
                        .init(color: Theme.gradientBottom, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(Theme.atmosphereBlue)
                    .frame(width: 260, height: 260)
                    .blur(radius: 40)
                    .position(x: proxy.size.width, y: 30)

                Circle()
                    .fill(Theme.atmosphereSky)
                    .frame(width: 340, height: 340)
                    .blur(radius: 50)
                    .position(x: 40, y: proxy.size.height * 0.79)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Modifiers

extension View {
    /// White rounded card with the soft blue shadow used across the app.
    func cardStyle(cornerRadius: CGFloat = 24, shadowRadius: CGFloat = 16) -> some View {
        background(Theme.card, in: .rect(cornerRadius: cornerRadius))
            .shadow(color: Theme.cardShadow, radius: shadowRadius, y: 4)
    }

    /// Keeps content at a comfortable width on iPad (and centered), full width on iPhone.
    func readableWidth(_ maxWidth: CGFloat = 640) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Components

/// Pill-shaped primary button ("Login").
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.accent, in: .capsule)
            .shadow(color: Theme.buttonShadow, radius: 12, y: 4)
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.6)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Small underlined text button ("Forgot Password?", "Login as Player").
struct LinkButton: View {
    let title: String
    var font: Font = .footnote.weight(.medium)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(font)
                .underline()
                .foregroundStyle(Theme.link)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Label + input container + inline error, matching the Figma form fields.
struct FormField<Content: View>: View {
    let title: String
    var error: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(error == nil ? Color.primary : Theme.error)

            content
                .padding(.horizontal, 13)
                .frame(minHeight: 50)
                .background(Theme.field, in: .rect(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(error == nil ? Theme.fieldBorder : Theme.error, lineWidth: 1)
                }

            if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Theme.error)
                    .padding(.leading, 13)
            }
        }
    }
}
