//
//  ServiceError.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// Errors from the shared data services (quizzes, categories, reports),
/// with messages that are safe to show on screen.
nonisolated enum ServiceError: LocalizedError, Equatable {
    case notFound
    case permissionDenied
    case codeUnavailable
    /// The item changed (e.g. on another device) so the action no longer applies.
    case outOfDate
    case network
    case unknown

    var errorDescription: String? {
        switch self {
        case .notFound:         "That item no longer exists."
        case .permissionDenied: "You don't have permission to do that."
        case .codeUnavailable:  "We couldn't create a code. Please try again."
        case .outOfDate:        "This changed on another device. Please reopen it."
        case .network:          "Check your internet connection and try again."
        case .unknown:          "Something went wrong. Please try again."
        }
    }

    /// Converts any error (usually from Firestore) into a ServiceError.
    init(_ error: Error) {
        if let error = error as? ServiceError {
            self = error
            return
        }
        let nsError = error as NSError
        // A ServiceError carried out of a live-game transaction (FirestoreChallengeService).
        if nsError.domain == "Apollio.LiveTransaction" {
            switch nsError.code {
            case 1: self = .notFound
            case 2: self = .outOfDate
            case 3: self = .permissionDenied
            default: self = .unknown
            }
            return
        }
        guard nsError.domain == FirestoreErrorDomain else {
            self = .unknown
            return
        }
        switch FirestoreErrorCode.Code(rawValue: nsError.code) {
        case .notFound:                      self = .notFound
        case .permissionDenied:              self = .permissionDenied
        case .unavailable, .deadlineExceeded: self = .network
        default:                             self = .unknown
        }
    }

    /// Runs `operation` (not async), turning any error it throws into a ServiceError.
    static func wrapSync<T>(_ operation: () throws -> T) throws -> T {
        do {
            return try operation()
        } catch {
            throw ServiceError(error)
        }
    }

    /// Runs `operation`, turning any error it throws into a ServiceError.
    static func wrap<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch {
            throw ServiceError(error)
        }
    }
}
