//
//  FirestoreUserService.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import FirebaseFirestore

/// Reads and writes user profiles in Firestore:
///   users/{uid}            the profile (AppUser)
///   usernames/{username}   { uid } — reserves each username, so no two users share one
/// Used by FirebaseAuthService. Feature 10 (Profile) will add editing here.
final class FirestoreUserService {
    private let db = Firestore.firestore()

    private var users: CollectionReference { db.collection("users") }
    private var usernames: CollectionReference { db.collection("usernames") }

    /// The profile for this UID, or nil if the document doesn't exist.
    func fetchUser(id: String) async throws -> AppUser? {
        try FirestoreCoding.decode(AppUser.self, from: try await users.document(id).getDocument())
    }

    /// Creates a new player profile with a unique username generated from the email.
    func createPlayer(id: String, fullName: String, email: String) async throws -> AppUser {
        for username in UsernameGenerator.candidates(fromEmail: email) {
            var user = AppUser(id: id, fullName: fullName, username: username, email: email)

            var data = try FirestoreCoding.encode(user)
            data["createdAt"] = FieldValue.serverTimestamp()

            let claimed = try await FirestoreReservation.claim(
                usernames.document(username),
                data: ["uid": id],
                with: [.init(reference: users.document(id), data: data)],
                in: db
            )
            if claimed {
                user.createdAt = .now
                return user
            }
        }
        throw AuthError.unknown
    }

    /// Deletes the profile and frees its username (used when deleting an account).
    func deleteUser(_ user: AppUser) async throws {
        let batch = db.batch()
        batch.deleteDocument(users.document(user.id))
        if !user.username.isEmpty {
            batch.deleteDocument(usernames.document(user.username))
        }
        try await batch.commit()
    }
}
