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
        let snapshot = try await users.document(id).getDocument()
        guard var data = snapshot.data() else { return nil }
        data["id"] = id
        return try Firestore.Decoder().decode(AppUser.self, from: data)
    }

    /// Creates a new player profile with a unique username generated from the email.
    func createPlayer(id: String, fullName: String, email: String) async throws -> AppUser {
        for username in UsernameGenerator.candidates(fromEmail: email) {
            var user = AppUser(id: id, fullName: fullName, username: username, email: email)

            var data = try Firestore.Encoder().encode(user)
            data.removeValue(forKey: "id")                       // the document ID is the UID
            data["createdAt"] = FieldValue.serverTimestamp()

            let claimed = try await Self.claim(
                username: username,
                profile: data,
                userRef: users.document(id),
                usernameRef: usernames.document(username),
                db: db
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

    /// In one transaction: if the username is free, reserve it and save the profile.
    /// Returns false if someone already has the username.
    /// `nonisolated`: Firestore runs the transaction block on its own queue, not the main thread.
    nonisolated private static func claim(
        username: String,
        profile: [String: Any],
        userRef: DocumentReference,
        usernameRef: DocumentReference,
        db: Firestore
    ) async throws -> Bool {
        let result = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                if try transaction.getDocument(usernameRef).exists { return false }
                transaction.setData(["uid": userRef.documentID], forDocument: usernameRef)
                transaction.setData(profile, forDocument: userRef)
                return true
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        return result as? Bool ?? false
    }
}
