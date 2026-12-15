//
//  CodeGenerator.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation

/// Random codes. The two formats never overlap, so a code alone tells which one it is:
/// - Quiz share codes (Feature 16): 6 letters and digits, e.g. "K7QM2P".
/// - Challenge join codes (Features 3 and 11): 6 digits, e.g. "274819".
/// Uniqueness is checked by the service that reserves the code in Firestore.
enum CodeGenerator {
    /// No 0/O or 1/I/L, which are easy to mix up. Always includes a letter.
    private static let shareCharacters = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
    private static let letters = Array("ABCDEFGHJKMNPQRSTUVWXYZ")

    static func shareCode() -> String {
        var code = (0..<5).map { _ in shareCharacters.randomElement()! }
        code.insert(letters.randomElement()!, at: Int.random(in: 0...5))
        return String(code)
    }

    static func joinCode() -> String {
        String(format: "%06d", Int.random(in: 0...999_999))
    }

    static func isShareCode(_ code: String) -> Bool {
        code.count == 6 && code.allSatisfy { shareCharacters.contains($0) } && code.contains { letters.contains($0) }
    }

    static func isJoinCode(_ code: String) -> Bool {
        code.count == 6 && code.allSatisfy(\.isASCII) && code.allSatisfy(\.isNumber)
    }
}
