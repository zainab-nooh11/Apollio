//
//  AppToast.swift
//  Apollio
//
//  Created by Zainab Nooh on 03/12/2026.
//

import SwiftUI

/// Small confirmation pill with a green check (Figma: Toast, e.g. "Email resent").
struct AppToast: View {
    let message: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.appPrimaryButtonText, Color.statusLive)
            Text(LocalizedStringKey(message))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
        }
        .padding(.leading, 14)
        .padding(.trailing, 18)
        .padding(.vertical, 12)
        .background(Capsule().fill(Color.appToastBackground))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Shows `message` as a toast near the bottom of the screen, then hides it automatically.
    /// Usage: .appToast("Email resent", isPresented: $viewModel.showsToast)
    func appToast(_ message: String, isPresented: Binding<Bool>, duration: Duration = .seconds(2)) -> some View {
        modifier(AppToastModifier(message: message, isPresented: isPresented, duration: duration))
    }
}

private struct AppToastModifier: ViewModifier {
    let message: String
    @Binding var isPresented: Bool
    let duration: Duration

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if isPresented {
                    AppToast(message: message)
                        .padding(.bottom, AppSpacing.large)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35), value: isPresented)
            .task(id: isPresented) {
                guard isPresented else { return }
                AccessibilityNotification.Announcement(message).post()   // VoiceOver reads it
                try? await Task.sleep(for: duration)
                if !Task.isCancelled { isPresented = false }
            }
    }
}

// MARK: - App-wide toasts

/// Shows toasts that must survive screen changes, e.g. "Account created successfully!"
/// while the app switches from Sign Up to the main tabs.
/// Created once in ApollioApp and shared through the environment:
///     @Environment(ToastCenter.self) private var toastCenter
///     toastCenter.show("Account created successfully!")
@Observable
final class ToastCenter {
    fileprivate struct Toast: Equatable {
        let id = UUID()
        let message: String
    }

    fileprivate var current: Toast?

    func show(_ message: String) {
        current = Toast(message: message)
    }
}

extension View {
    /// Displays ToastCenter toasts above everything else. Apply once, at the app root.
    func appToastHost(duration: Duration = .seconds(2.5)) -> some View {
        modifier(AppToastHostModifier(duration: duration))
    }
}

private struct AppToastHostModifier: ViewModifier {
    let duration: Duration
    /// Optional, so previews without a ToastCenter still work.
    @Environment(ToastCenter.self) private var toastCenter: ToastCenter?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast = toastCenter?.current {
                    AppToast(message: toast.message)
                        .padding(.horizontal, AppSpacing.large)
                        .padding(.bottom, AppSpacing.large)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .id(toast.id)
                        .allowsHitTesting(false)   // never blocks the screen underneath
                }
            }
            .animation(.spring(duration: 0.35), value: toastCenter?.current)
            // Restarts for every new toast, so a second toast gets its full duration.
            .task(id: toastCenter?.current?.id) {
                guard let toast = toastCenter?.current else { return }
                AccessibilityNotification.Announcement(toast.message).post()
                try? await Task.sleep(for: duration)
                if !Task.isCancelled, toastCenter?.current == toast {
                    toastCenter?.current = nil
                }
            }
    }
}

#Preview {
    AppToast(message: "Email resent")
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appScreenBackground()
}
