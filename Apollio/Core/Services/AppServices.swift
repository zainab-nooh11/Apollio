//
//  AppServices.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import Foundation
import Observation

/// The shared data services (quizzes, categories, reports, challenges, tournaments), created once in ApollioApp and shared through the environment:
///     @Environment(AppServices.self) private var services
///     ... MyViewModel(quizService: services.quizzes)
/// Uses Firebase when it's configured, otherwise in-memory mocks.
/// Sign-in and the current user are in SessionManager, not here.
@Observable
final class AppServices {
    let quizzes: any QuizService
    let categories: any CategoryService
    let reports: any ReportService
    /// Challenges the user hosts (Features 2–4).
    let challenges: any ChallengeService
    /// Tournaments the user hosts. Players read them through PlayDependencies.
    let tournaments: any TournamentHostService
    /// XP, streak, wins and history (Feature 10).
    let progress: any ProgressService

    init(quizzes: any QuizService, categories: any CategoryService, reports: any ReportService,
         challenges: any ChallengeService, tournaments: any TournamentHostService, progress: any ProgressService) {
        self.quizzes = quizzes
        self.categories = categories
        self.reports = reports
        self.challenges = challenges
        self.tournaments = tournaments
        self.progress = progress
    }

    /// Firebase services, or mocks when GoogleService-Info.plist is missing.
    static func live() -> AppServices {
        guard FirebaseSetup.isConfigured else { return .preview }
        let challenges = FirestoreChallengeService()
        return AppServices(quizzes: FirestoreQuizService(),
                           categories: FirestoreCategoryService(),
                           reports: FirestoreReportService(),
                           challenges: challenges,
                           tournaments: FirestoreTournamentHostService(challenges: challenges),
                           progress: FirestoreProgressService())
    }

    /// Fresh in-memory services with sample data, for SwiftUI previews.
    static var preview: AppServices {
        let challenges = MockChallengeService()
        return AppServices(quizzes: MockQuizService(), categories: MockCategoryService(), reports: MockReportService(),
                           challenges: challenges, tournaments: MockTournamentHostService(challenges: challenges),
                           progress: MockProgressService())
    }
}
