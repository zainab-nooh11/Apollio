//
//  MainTabView.swift
//  Apollio
//
//  Created by Zainab Nooh on 26/11/2026.
//

import SwiftUI

/// Main app shell shown after login. Each tab has its own NavigationStack,
/// so the native glass tab bar and back buttons work automatically.
/// Teammates: replace the ComingSoonView for your tab with your root screen.
struct MainTabView: View {
    @State private var selection: AppTab = .home
    /// Home tab path, so the host flow (Features 2–4) can return to My Challenges.
    @State private var hostNavigator = HostNavigator()
    /// Changes when a button opens Profile, so it starts at the main screen, not where it was left.
    @State private var profileVisit = 0
    @Environment(AppServices.self) private var services
    @Environment(SessionManager.self) private var session

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases) { tab in
                Tab(tab.title, systemImage: tab.systemImage, value: tab) {
                    if tab == .home {
                        NavigationStack(path: $hostNavigator.path) {
                            destination(for: tab).hostDestinations()
                        }
                    } else {
                        NavigationStack {
                            destination(for: tab)
                        }
                        .id(tab == .profile ? profileVisit : 0)
                    }
                }
            }
        }
        .environment(\.symbolVariants, .none)
        .tint(Color.appPrimaryButton)
        .environment(hostNavigator)
        .environment(\.selectTab, SelectTabAction { tab in
            if tab == .profile { profileVisit += 1 }
            selection = tab
        })
        // At launch and after a rename: quizzes, challenges and tournaments show the current name.
        .task(id: session.currentUser?.fullName) {
            guard let user = session.currentUser else { return }
            await CopiedNameSync.run(for: user, quizzes: services.quizzes, challenges: services.challenges,
                                     tournaments: services.tournaments)
        }
        // At launch, after a rename and after earning XP: keeps the player's Rankings entry current.
        .task(id: session.currentUser.map { "\($0.id)|\($0.fullName)|\($0.xp)" }) {
            guard let user = session.currentUser, user.xp > 0 else { return }
            try? await services.progress.publishRanking(userId: user.id)
        }
    }

    @ViewBuilder
    private func destination(for tab: AppTab) -> some View {
        switch tab {
        case .home:       HomeView()                             // Zainab (Feature 1; host flow: Feature 2)
        case .play:       PlayRootView(service: PlayDependencies.service)         // Layal
        case .createQuiz: CreateQuizHomeView()                   // Ejlal
        case .profile:    ProfileView(challengeService: services.challenges, quizService: services.quizzes)   // Zainab (Feature 10)
        }
    }
}

#Preview("Light") { MainTabView().environment(SessionManager.preview).environment(AppServices.preview).preferredColorScheme(.light) }
#Preview("Dark") { MainTabView().environment(SessionManager.preview).environment(AppServices.preview).preferredColorScheme(.dark) }
