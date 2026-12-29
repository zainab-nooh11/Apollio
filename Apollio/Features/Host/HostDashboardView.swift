//
//  HostDashboardView.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import SwiftUI

/// Host Dashboard (Figma: HostDashboard). Entry point of the host flow.
struct HostDashboardView: View {
    @State private var viewModel: HostDashboardViewModel
    @Environment(HostNavigator.self) private var navigator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(service: any ChallengeService, hostId: String) {
        _viewModel = State(initialValue: HostDashboardViewModel(service: service, hostId: hostId))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Figma: gradient header with the title and counts.
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("Create and manage your challenges"))
                        .font(.appLargeTitle)
                        .foregroundStyle(.white)
                        .accessibilityAddTraits(.isHeader)
                    Text(L("Host a live quiz for friends, classmates or anyone."))
                        .font(.appSubheadline)
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.top, 4)
                    stats
                        .padding(.top, AppSpacing.medium + 4)
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.small)
                .padding(.bottom, AppSpacing.large)
                .readableContentWidth()
                .appHeaderBanner()

                VStack(alignment: .leading, spacing: AppSpacing.small + 4) {
                    HostSectionTitle(title: L("What would you like to do?"))
                    AppCard {
                        // Same 18pt gap at the card's edges and on both sides of the divider.
                        VStack(spacing: AppSpacing.small) {
                            Button { navigator.push(.selectQuiz) } label: {
                                HostActionRow(systemImage: "person.2", title: "Host a challenge",
                                              subtitle: L("Select a quiz and set up your challenge"))
                            }
                            Divider().padding(.leading, 56)
                            Button { navigator.push(.myChallenges) } label: {
                                HostActionRow(systemImage: "trophy", title: "My Challenges",
                                              subtitle: L("View and manage your challenges"))
                            }
                            Divider().padding(.leading, 56)
                            Button { navigator.push(.tournaments) } label: {
                                HostActionRow(systemImage: "flag.checkered", title: "My Tournaments",
                                              subtitle: L("Combine 2 or 3 challenges into one tournament"))
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, -AppSpacing.small)
                    }
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.large)
                .padding(.bottom, AppSpacing.medium)
                .readableContentWidth()
            }
        }
        .appScreenBackground()
        .appNavigationBar(L("Host Dashboard"))
        .toolbarColorScheme(.dark, for: .navigationBar)   // white title over the banner
        .task { await viewModel.load() }
        .refreshable { await viewModel.load() }
    }

    /// Side by side; stacked at accessibility text sizes so labels never truncate.
    private var stats: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AppSpacing.small + 4))
            : AnyLayout(HStackLayout(spacing: AppSpacing.small + 4))
        return layout {
            HostStatTile(value: viewModel.count(of: .live), label: L("Live"), tint: .statusLiveText)
            HostStatTile(value: viewModel.count(of: .waiting), label: L("Waiting"), tint: .statusWaitingText)
            HostStatTile(value: viewModel.count(of: .completed), label: L("Completed"), tint: .statusCompletedText)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Small number tile in the dashboard header (Figma: Active / Waiting / Completed).
private struct HostStatTile: View {
    let value: Int?
    let label: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.map(String.init) ?? "–")
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(L(label))
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Color.appTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: AppRadius.field, style: .continuous).fill(Color.appSurface))
        .appCardShadow()
        .animation(.default, value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value.map(String.init) ?? "loading")")
    }
}

#Preview("Light") {
    NavigationStack { HostDashboardView(service: MockChallengeService(), hostId: "player-001") }
        .environment(HostNavigator())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { HostDashboardView(service: MockChallengeService(), hostId: "player-001") }
        .environment(HostNavigator())
        .preferredColorScheme(.dark)
}
