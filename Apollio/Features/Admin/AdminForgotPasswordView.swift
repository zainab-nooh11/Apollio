//
//  AdminForgotPasswordView.swift
//  Apollio
//
//  Created by Zahra on 10/12/2026.
//

import SwiftUI

struct AdminForgotPasswordView: View {
    let email: String
    let sendReset: (String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var sentTo: String?

    var body: some View {
        ForgotPasswordView(
            email: email,
            sendReset: sendReset,
            onEmailSent: { sentTo = $0 }
        )
        .alert(L("Check your email"), isPresented: Binding(
            get: { sentTo != nil },
            set: { if !$0 { sentTo = nil } }
        )) {
            Button(L("OK")) { dismiss() }
        } message: {
            Text("\(L("We sent a password reset link to")) \(sentTo ?? L("your email")).")
        }
    }
}
