//
//  AppAppearance.swift
//  Apollio
//
//  Created by Zahra on 15/12/2026.
//

import SwiftUI
import Observation

// MARK: - Preference keys (saved on the device with @AppStorage)

enum AppPreferenceKey {
    static let language = "app.language"
    static let theme = "app.theme"
    static let textSize = "app.textSize"
}

/// A choice with a title, shown in a menu or a picker field.
protocol SettingsChoice: CaseIterable, Identifiable, Hashable {
    var title: String { get }
}

// MARK: - Language

enum AppLanguage: String, SettingsChoice {
    case english, arabic

    var id: String { rawValue }

    /// Every language is written in its own language, so people can always find theirs.
    var title: String {
        switch self {
        case .english: "English"
        case .arabic:  "العربية"
        }
    }

    var layoutDirection: LayoutDirection {
        self == .arabic ? .rightToLeft : .leftToRight
    }

    var locale: Locale {
        Locale(identifier: self == .arabic ? "ar" : "en")
    }
}

// MARK: - Theme

enum AppThemeChoice: String, SettingsChoice {
    case system, dark, light

    var id: String { rawValue }

    /// English words. Show them with L(choice.title).
    var title: String {
        switch self {
        case .system: "System (Default)"
        case .dark:   "Dark"
        case .light:  "Light"
        }
    }

    /// nil = follow the phone's setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .dark:   .dark
        case .light:  .light
        }
    }
}

// MARK: - Text size

enum AppTextSizeChoice: String, SettingsChoice {
    case small, standard, large

    var id: String { rawValue }

    var title: String {
        switch self {
        case .small:    "Small"
        case .standard: "Default"
        case .large:    "Large"
        }
    }

    /// nil = follow the phone's own text size setting.
    var dynamicTypeSize: DynamicTypeSize? {
        switch self {
        case .small:    .small
        case .standard: nil
        case .large:    .xxLarge
        }
    }
}

// MARK: - Translating texts

/// Holds the chosen language. It is @Observable, so every screen that calls L(...) redraws by itself
/// the moment the language changes.
@Observable
@MainActor
final class Localizer {
    static let shared = Localizer()

    private var storedLanguage: String

    private init() {
        storedLanguage = UserDefaults.standard.string(forKey: AppPreferenceKey.language) ?? AppLanguage.english.rawValue
    }

    var language: AppLanguage {
        get { AppLanguage(rawValue: storedLanguage) ?? .english }
        set {
            storedLanguage = newValue.rawValue
            UserDefaults.standard.set(newValue.rawValue, forKey: AppPreferenceKey.language)
        }
    }

    func translate(_ text: String) -> String {
        guard language == .arabic else { return text }
        // Exact text first, then texts with numbers or names in them (ArabicPatterns).
        return ArabicStrings.translations[text] ?? ArabicPatterns.translate(text)
    }
}

/// L("Settings") → "Settings" in English, "الإعدادات" in Arabic.
@MainActor
func L(_ text: String) -> String {
    Localizer.shared.translate(text)
}

// MARK: - Applying everything to the whole app

struct AppAppearanceModifier: ViewModifier {
    @AppStorage(AppPreferenceKey.theme) private var theme: AppThemeChoice = .system
    @AppStorage(AppPreferenceKey.textSize) private var textSize: AppTextSizeChoice = .standard

    func body(content: Content) -> some View {
        // Reading the language here makes the whole app redraw when it changes.
        let language = Localizer.shared.language

        return Group {
            if let size = textSize.dynamicTypeSize {
                content.dynamicTypeSize(size)
            } else {
                content
            }
        }
        .preferredColorScheme(theme.colorScheme)
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, language.locale)
    }
}

extension View {
    func appAppearance() -> some View {
        modifier(AppAppearanceModifier())
    }
}
