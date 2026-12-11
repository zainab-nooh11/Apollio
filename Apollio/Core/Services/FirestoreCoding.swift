//
//  FirestoreCoding.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// Converts shared models to and from Firestore documents.
/// The document ID is the model's `id`, so `id` is never saved as a field.
enum FirestoreCoding {
    /// The model in this document, or nil if the document doesn't exist.
    static func decode<T: Decodable>(_ type: T.Type, from snapshot: DocumentSnapshot) throws -> T? {
        guard var data = snapshot.data() else { return nil }
        data["id"] = snapshot.documentID
        return try Firestore.Decoder().decode(T.self, from: data)
    }

    /// Every document in a query result. A document that can't be decoded is skipped
    /// (and logged), so one bad document doesn't break a whole list.
    static func decodeAll<T: Decodable>(_ type: T.Type, from snapshot: QuerySnapshot) -> [T] {
        snapshot.documents.compactMap { document in
            do {
                return try decode(T.self, from: document)
            } catch {
                print("⚠️ Skipped \(document.reference.path): \(error)")
                return nil
            }
        }
    }

    /// The document fields for a model, without `id`.
    static func encode<T: Encodable>(_ value: T) throws -> [String: Any] {
        var data = try Firestore.Encoder().encode(value)
        data.removeValue(forKey: "id")
        return data
    }
}
