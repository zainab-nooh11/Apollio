//
//  ReportProblemViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation
import UIKit

/// One picture attached to the message.
struct ProblemAttachment: Identifiable, Equatable {
    let id = UUID()
    /// JPEG data, already made smaller.
    let data: Data
}

@Observable
@MainActor
final class ReportProblemViewModel {
    /// Where the message goes (Figma: "To:").
    static let supportEmail = "customerservice@apollio.app"
    /// How many pictures can be attached to one message.
    static let maxAttachments = 3

    var message = ""
    var messageError: String?
    private(set) var attachments: [ProblemAttachment] = []
    private(set) var isSending = false
    private(set) var sendError: String?
    /// True after sending: the view shows "Message sent" and then goes back.
    var didSend = false

    /// Shown in the "From:" line (the admin's or the player's email).
    let fromEmail: String
    private let service: any ProblemReportService

    init(fromEmail: String, service: any ProblemReportService) {
        self.fromEmail = fromEmail
        self.service = service
    }

    var canAddAttachment: Bool { attachments.count < Self.maxAttachments }
    var remainingAttachments: Int { Self.maxAttachments - attachments.count }

    // MARK: Pictures

    /// Adds a picture from the photo library or the camera. Big pictures are made smaller first,
    /// so the email stays light.
    func addAttachment(_ data: Data) {
        guard canAddAttachment, let small = Self.compressed(data) else { return }
        attachments.append(ProblemAttachment(data: small))
    }

    func removeAttachment(_ attachment: ProblemAttachment) {
        attachments.removeAll { $0.id == attachment.id }
    }

    /// Fits the picture inside 1600 × 1600 points and saves it as a JPEG.
    private static func compressed(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longestSide = max(image.size.width, image.size.height)
        let scale = min(1, 1600 / max(longestSide, 1))
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resized.jpegData(compressionQuality: 0.7)
    }

    // MARK: Send

    func send() async {
        guard !isSending else { return }

        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            messageError = L("Write your message first")
            return
        }

        isSending = true
        defer { isSending = false }

        do {
            try await service.sendProblemReport(from: fromEmail, message: text, attachments: attachments.map(\.data))
            sendError = nil
            message = ""
            attachments = []
            didSend = true
        } catch {
            sendError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }
}
