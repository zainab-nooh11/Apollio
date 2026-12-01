//
//  AdminServices.swift
//  Apollio
//
//  Created by Zahra
//

import Foundation

// MARK: - Protocols

protocol AdminAuthService: Sendable {
    func signIn(email: String, password: String) async throws -> AdminUser
    func signOut() throws
}

protocol AdminStatsService: Sendable {
    func fetchStats() async throws -> AdminStats
}

// MARK: - Mock implementations (demo / previews)

struct MockAdminAuthService: AdminAuthService {
    /// Demo credentials:  admin@apollio.com  /  Admin123!
    func signIn(email: String, password: String) async throws -> AdminUser {
        try await Task.sleep(for: .milliseconds(900))
        guard email.lowercased() == "admin@apollio.com", password == "Admin123!" else {
            throw AdminAuthError.invalidCredentials
        }
        return AdminUser(id: "admin-001", displayName: "Admin", email: email)
    }

    func signOut() throws {}
}

struct MockAdminStatsService: AdminStatsService {
    func fetchStats() async throws -> AdminStats {
        try await Task.sleep(for: .milliseconds(500))
        return AdminStats(users: 1_423, openReports: 12, liveChallenges: 37)
    }
}

// MARK: - Firebase implementation
// Only compiled once the Firebase packages are added to the project.
// ASSUMPTION: admins are stored in Firestore at users/{uid} with role == "admin".
// Change the collection/field names to match your friend's data model.

#if canImport(FirebaseAuth) && canImport(FirebaseFirestore)
import FirebaseAuth
import FirebaseFirestore

struct FirebaseAdminAuthService: AdminAuthService {
    func signIn(email: String, password: String) async throws -> AdminUser {
        let uid: String
        do {
            uid = try await Auth.auth().signIn(withEmail: email, password: password).user.uid
        } catch {
            throw AdminAuthError.invalidCredentials
        }

        let snapshot = try await Firestore.firestore().collection("users").document(uid).getDocument()
        let data = snapshot.data() ?? [:]

        guard data["role"] as? String == "admin" else {
            try? Auth.auth().signOut()
            throw AdminAuthError.notAnAdministrator
        }

        return AdminUser(id: uid, displayName: data["fullName"] as? String ?? "Admin", email: email)
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }
}
#endif
