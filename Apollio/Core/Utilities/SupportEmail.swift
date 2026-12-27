//
//  SupportEmail.swift
//  Apollio
//
//  Created by Zainab Nooh on 24/12/2026.
//

import Foundation

/// Apollio's support inbox, shared by every screen that offers Contact Support.
enum SupportEmail {
    static let address = "apollio.support@gmail.com"
}

/// An email to Apollio Support, opened in the user's mail app (see `contactSupport(_:)`).
struct SupportRequest: Hashable, Sendable {
    var subject: String
    var body: String

    /// mailto: link with the subject and body filled in.
    var mailURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = SupportEmail.address
        components.queryItems = [URLQueryItem(name: "subject", value: subject),
                                 URLQueryItem(name: "body", value: body)]
        return components.url
    }

    /// An appeal against a suspension or removal. Only the account email is filled in: the
    /// admin's reason stays out of the email for privacy (support can look it up).
    static func appeal(for error: AuthError, accountEmail: String) -> SupportRequest {
        let decision = if case .accountRemoved = error { "removed" } else { "suspended" }
        let email = accountEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        return SupportRequest(
            subject: "Appeal: account \(decision)",
            body: """
            Hello Apollio Support,

            My Apollio account was \(decision). Please review this decision.

            Account email: \(email.isEmpty ? "(please add it)" : email)

            Why I think it should be reviewed:


            """
        )
    }
}

extension AuthError {
    /// Suspended or removed by an admin, so the user may want to contact support.
    var isAccountBlocked: Bool {
        switch self {
        case .accountSuspended, .accountRemoved: true
        default: false
        }
    }
}
