//
//  ContactSupport.swift
//  Apollio
//
//  Created by Zainab Nooh on 24/12/2026.
//

import SwiftUI
import UIKit

extension View {
    /// Opens `request` as a new email to Apollio Support when it's set, then clears it.
    /// Where no mail app is set up (such as the Simulator), shows the address with Copy Email.
    func contactSupport(_ request: Binding<SupportRequest?>) -> some View {
        modifier(ContactSupportModifier(request: request))
    }
}

private struct ContactSupportModifier: ViewModifier {
    @Binding var request: SupportRequest?

    @Environment(\.openURL) private var openURL
    @State private var showsFallback = false

    func body(content: Content) -> some View {
        content
            .onChange(of: request) { _, newRequest in
                guard let newRequest else { return }
                request = nil
                guard let url = newRequest.mailURL else { return showsFallback = true }
                openURL(url) { accepted in
                    if !accepted { showsFallback = true }
                }
            }
            .alert("Contact Apollio Support", isPresented: $showsFallback) {
                Button("Copy Email") { UIPasteboard.general.string = SupportEmail.address }
                Button("OK", role: .cancel) {}
            } message: {
                Text(L("There's no email app set up on this device. Write to \(SupportEmail.address) from any email app."))
            }
    }
}
