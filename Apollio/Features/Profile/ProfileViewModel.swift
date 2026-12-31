//
//  ProfileViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import Foundation
import Observation

/// Statistics for ProfileView. The name, level and streak come from SessionManager's current user;
/// the created totals are counted in Firestore, so they're always right (FIREBASE_SCHEMA.md, users/).
@Observable
final class ProfileViewModel {
    /// Nil until loaded.
    private(set) var challengesCreated: Int?
    private(set) var quizzesCreated: Int?
    private(set) var errorMessage: String?
    private(set) var isSavingPhoto = false
    var photoError: String?

    private let challengeService: any ChallengeService
    private let quizService: any QuizService

    init(challengeService: any ChallengeService, quizService: any QuizService) {
        self.challengeService = challengeService
        self.quizService = quizService
    }

    /// Loads both totals. Called each time Profile appears, since they change in other tabs.
    func load(userId: String) async {
        do {
            async let challenges = challengeService.challengeCount(hostedBy: userId)
            async let quizzes = quizService.quizCount(ownedBy: userId)
            let totals = try await (challenges, quizzes)
            challengesCreated = totals.0
            quizzesCreated = totals.1
            errorMessage = nil
        } catch is CancellationError {
            // The screen was closed while loading.
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = L("Couldn't load your statistics. Pull down to try again.")
        }
    }

    /// Shrinks and saves a new picture, or removes the current one when nil.
    /// Returns true when it was saved.
    func savePhoto(_ data: Data?, session: SessionManager) async -> Bool {
        guard !isSavingPhoto else { return false }
        isSavingPhoto = true
        defer { isSavingPhoto = false }
        var photo: Data?
        if let data {
            photo = ProfilePhoto.compressed(data)
            guard photo != nil else {
                photoError = L("That picture can't be used. Please choose another one.")
                return false
            }
        }
        do {
            try await session.updatePhoto(photo)
            return true
        } catch {
            photoError = (error as? LocalizedError)?.errorDescription ?? AuthError.unknown.errorDescription
            return false
        }
    }
}
