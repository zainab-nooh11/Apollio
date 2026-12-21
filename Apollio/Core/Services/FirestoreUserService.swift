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
///   users/{uid}/plays      history (written by FirestoreProgressService)
///   usernames/{username}   { uid } — reserves each username, so no two users share one
/// Used by FirebaseAuthService.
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

    /// Saves a new name and username (Edit Profile). A new username is reserved, saved and the old
    /// one released in one transaction, so a username is never lost or shared.
    func updateProfile(_ user: AppUser, fullName: String, username: String) async throws -> AppUser {
        let profile = users.document(user.id)
        if username == user.username {
            try await profile.updateData(["fullName": fullName])
        } else {
            let claimed = try await FirestoreReservation.claim(
                usernames.document(username),
                data: ["uid": user.id],
                with: [.init(reference: profile, data: ["fullName": fullName, "username": username], merge: true)],
                releasing: user.username.isEmpty ? nil : usernames.document(user.username),
                in: db
            )
            guard claimed else { throw AuthError.usernameTaken }
        }
        var updated = user
        updated.fullName = fullName
        updated.username = username
        return updated
    }

    /// Saves the profile picture inside the profile, or removes it when nil.
    func updatePhoto(_ photo: Data?, of userId: String) async throws {
        try await users.document(userId).updateData(["photo": photo ?? FieldValue.delete()])
    }

    /// Deletes the profile and its history, and frees its username (used when deleting an account).
    func deleteUser(_ user: AppUser) async throws {
        let batch = db.batch()
        batch.deleteDocument(users.document(user.id))
        if !user.username.isEmpty {
            batch.deleteDocument(usernames.document(user.username))
        }
        // Firestore keeps subcollections, so the history is deleted too (at most 500 writes per batch).
        let plays = try await users.document(user.id).collection("plays").getDocuments(source: .server).documents.map(\.reference)
        plays.prefix(400).forEach { batch.deleteDocument($0) }
        try await batch.commit()
        for start in stride(from: 400, to: plays.count, by: 400) {
            let more = db.batch()
            plays[start..<min(start + 400, plays.count)].forEach { more.deleteDocument($0) }
            try await more.commit()
        }
    }
}
