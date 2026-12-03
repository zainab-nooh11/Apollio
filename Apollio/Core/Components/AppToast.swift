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
                .foregroundStyle(.white, Color.statusLive)
            Text(message)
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

#Preview {
    AppToast(message: "Email resent")
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appScreenBackground()
}
