//
//  StateViews.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// Empty state with icon, message and optional button.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            Image(systemName: systemImage)
                .font(.system(size: 48))
                .foregroundStyle(Color.brandGold)
            Text(LocalizedStringKey(title)).font(.appTitle).foregroundStyle(Color.appTextPrimary)
            Text(LocalizedStringKey(message))
                .font(.appBody)
                .foregroundStyle(Color.appTextSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, action: action)
                    .padding(.top, AppSpacing.small)
            }
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: 400)
        .accessibilityElement(children: .contain)
    }
}

/// Red banner for form or network errors.
struct ErrorBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.circle.fill")
            .font(.appSubheadline)
            .foregroundStyle(Color.appError)
            .padding(AppSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: AppRadius.field)
                    .fill(Color.appErrorBackground)
            )
    }
}

/// Fades the screen and shows a spinner (Figma: Login-Loading).
/// Usage: .loadingOverlay(isLoading, message: "Checking your details…")
private struct LoadingOverlayModifier: ViewModifier {
    let isLoading: Bool
    let message: String?

    func body(content: Content) -> some View {
        content
            .disabled(isLoading)
            .overlay {
                if isLoading {
                    ZStack {
                        // Uses the background colour, so it lightens in light mode and dims in dark mode.
                        Color.appBackgroundTop.opacity(0.6).ignoresSafeArea()
                        VStack(spacing: AppSpacing.medium) {
                            ProgressView()
                                .controlSize(.large)
                                .tint(Color.brandBlueText)
                            if let message {
                                Text(LocalizedStringKey(message))
                                    .font(.appHeadline)
                                    .foregroundStyle(Color.appTextPrimary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(AppSpacing.large)
                    }
                    .transition(.opacity)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isLoading)
    }
}

extension View {
    func loadingOverlay(_ isLoading: Bool, message: String? = nil) -> some View {
        modifier(LoadingOverlayModifier(isLoading: isLoading, message: message))
    }
}
