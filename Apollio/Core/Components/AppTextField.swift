//
//  AppTextField.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// Labelled field (Figma: Card / Form fields). Optional password mode and error text.
///
/// Apply .textContentType, .submitLabel and .onSubmit from outside as usual.
/// For focus control (moving to the next field, jumping to an invalid field) pass `isFocused`.
struct AppTextField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var errorMessage: String? = nil
    /// Red border without a message, e.g. both fields after "incorrect email or password".
    var isInvalid = false
    var keyboard: UIKeyboardType = .default
    /// Use .words for names. Emails and usernames keep the default (.never).
    var autocapitalization: TextInputAutocapitalization = .never
    /// Optional two-way focus binding. True moves the cursor into this field.
    var isFocused: Binding<Bool>? = nil

    @State private var isRevealed = false
    @FocusState private var hasFocus: Bool
    /// iOS clears a password field on the first keystroke after it regains focus.
    /// While this is true, that first edit is turned back into a normal edit.
    @State private var restoresNextSecureEdit = false

    private var prompt: Text {
        Text(LocalizedStringKey(placeholder)).foregroundStyle(Color.appPlaceholder)
    }

    private var hasError: Bool { errorMessage != nil || isInvalid }
    private var isMasked: Bool { isSecure && !isRevealed }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(title))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(hasError ? Color.appError : Color.appTextPrimary)
                .accessibilityHidden(true)   // the field itself is labelled with the title

            HStack(spacing: AppSpacing.small) {
                Group {
                    if isMasked {
                        SecureField(title, text: $text, prompt: prompt)
                    } else {
                        TextField(title, text: $text, prompt: prompt)
                            .keyboardType(keyboard)
                            .textInputAutocapitalization(autocapitalization)
                            .autocorrectionDisabled()
                    }
                }
                .focused($hasFocus)
                .font(.appBody)
                .foregroundStyle(Color.appTextPrimary)
                .accessibilityHint(errorMessage ?? "")

                if isSecure {
                    Button(action: toggleReveal) {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .foregroundStyle(Color.appTextSecondary)
                            .frame(width: 44, height: 44)      // full-size tap target
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -10)                   // keep the icon visually aligned
                    .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .background(RoundedRectangle(cornerRadius: AppRadius.field).fill(Color.appFieldFill))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    // Figma: thin light border at rest, red border on error.
                    .strokeBorder(hasError ? Color.appError : Color.appBorder.opacity(0.6), lineWidth: 1)
            )

            if let errorMessage, !errorMessage.isEmpty {
                Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                    .labelStyle(ErrorLabelStyle())
                    .padding(.leading, 4)
                    .transition(.opacity)
                    .accessibilityHidden(true)   // read as the field's hint instead
            }
        }
        .animation(.easeOut(duration: 0.2), value: errorMessage)
        // Keep the internal focus and the caller's binding in sync.
        .onAppear { if isFocused?.wrappedValue == true { hasFocus = true } }
        .onChange(of: isFocused?.wrappedValue ?? false) { _, shouldFocus in
            if hasFocus != shouldFocus { hasFocus = shouldFocus }
        }
        .onChange(of: hasFocus) { _, focused in
            if let isFocused, isFocused.wrappedValue != focused { isFocused.wrappedValue = focused }
            restoresNextSecureEdit = focused && isMasked && !text.isEmpty
        }
        .onChange(of: text) { oldValue, newValue in
            preserveSecureText(oldValue: oldValue, newValue: newValue)
        }
    }

    /// Shows or hides the password without dismissing the keyboard.
    private func toggleReveal() {
        let wasFocused = hasFocus
        isRevealed.toggle()
        // The field is swapped (SecureField <-> TextField), so focus the new one.
        if wasFocused {
            Task { @MainActor in hasFocus = true }
        }
    }

    /// Undoes iOS clearing the password on the first keystroke after refocusing.
    /// Only the first edit is checked, and only when it replaced the whole text
    /// with a single character (typed) or nothing (backspace).
    private func preserveSecureText(oldValue: String, newValue: String) {
        guard restoresNextSecureEdit else { return }
        restoresNextSecureEdit = false
        guard oldValue.count > 1, newValue.count <= 1,
              newValue != String(oldValue.dropLast())   // a normal single backspace
        else { return }
        text = newValue.isEmpty ? String(oldValue.dropLast()) : oldValue + newValue
    }
}

/// Small red icon + text under a field. The icon means errors aren't shown by colour alone.
private struct ErrorLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            configuration.icon
            configuration.title
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(Color.appError)
    }
}
