//
//  FirestoreReservation.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// Reserves a unique value (username, quiz share code, challenge join code) by
/// creating a document whose ID is that value, e.g. usernames/sara.ali.
enum FirestoreReservation {
    /// A write done in the same transaction as the reservation.
    /// `nonisolated`: a plain value that `claim` reads inside the transaction block,
    /// off the main thread (the project's default isolation is MainActor).
    nonisolated struct Write {
        let reference: DocumentReference
        let data: [String: Any]
        var merge = false
    }

    /// In one transaction: if `reference` doesn't exist yet, creates it with `data`
    /// and applies `otherWrites`. Returns false if the value is already taken.
    /// `oldReference` is the reservation it replaces (e.g. the previous username), deleted with it.
    /// `nonisolated`: Firestore runs the transaction block on its own queue, not the main thread.
    nonisolated static func claim(
        _ reference: DocumentReference,
        data: [String: Any],
        with otherWrites: [Write] = [],
        releasing oldReference: DocumentReference? = nil,
        in db: Firestore
    ) async throws -> Bool {
        let result = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                if try transaction.getDocument(reference).exists { return false }
                transaction.setData(data, forDocument: reference)
                for write in otherWrites {
                    transaction.setData(write.data, forDocument: write.reference, merge: write.merge)
                }
                if let oldReference { transaction.deleteDocument(oldReference) }
                return true
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        return result as? Bool ?? false
    }
}
