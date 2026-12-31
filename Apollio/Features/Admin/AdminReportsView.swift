//
//  AdminReportsView.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//

import SwiftUI

struct AdminReportsView: View {
    @State private var viewModel: AdminReportsViewModel

    init(viewModel: AdminReportsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        ScrollView {
            VStack(spacing: AppSpacing.medium) {
                ScreenHeader(eyebrow: L("ADMIN"), title: L("View Reports"))

                Picker(L("Show"), selection: $viewModel.tab) {
                    ForEach(ReportTab.allCases) { tab in
                        Text(L(viewModel.title(for: tab))).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.loadFailed {
                    ErrorBanner(message: L("Couldn't load the reports. Pull down to try again."))
                }

                if viewModel.isLoading {
                    ProgressView()
                        .padding(.top, AppSpacing.extraLarge)
                } else if viewModel.visibleReports.isEmpty {
                    emptyState
                } else {
                    AdminListCard {
                        ForEach(viewModel.visibleReports) { report in
                            if report.id != viewModel.visibleReports.first?.id {
                                AdminRowDivider()
                            }
                            NavigationLink(value: ReviewReportRoute(reportID: report.id)) {
                                ReportRow(report: report)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(L("Tap a report to review it"))
                        .font(.appBody)
                        .foregroundStyle(Color.appTextSecondary)
                        .padding(.top, AppSpacing.small)
                }
            }
            .padding(AppSpacing.medium)
            .readableContentWidth()
        }
        .refreshable { await viewModel.load() }
        .appScreenBackground()
        .appNavigationBar(L("Reports"))
        .task { await viewModel.load() }
    }

    /// Figma: a search icon in a tile and "No Resolved Reports".
    private var emptyState: some View {
        VStack(spacing: AppSpacing.medium) {
            AdminIconTile(systemImage: "magnifyingglass", size: 72)
            Text(L(viewModel.emptyTitle))
                .font(.appHeadline)
                .foregroundStyle(Color.appTextPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Tag colors (Figma: Open green, AI blue)

extension ManagedReport {
    var tagColor: Color {
        if isResolved { return Color.appTextSecondary }
        return source == .wordFilter ? Color.brandBlueText : Color.brandGreen
    }
}

private struct ReportRow: View {
    let report: ManagedReport

    var body: some View {
        HStack(spacing: 12) {
            AdminIconTile(systemImage: "flag")

            VStack(alignment: .leading, spacing: 2) {
                Text(masked(report.title))
                    .font(.appBody)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
                Text(L(report.listSubtitle))
                    .font(.appFootnote)
                    .foregroundStyle(Color.appTextPrimary)
                    .multilineTextAlignment(.leading)
            }

            Spacer(minLength: AppSpacing.small)

            AdminStatusText(title: report.tagTitle, color: report.tagColor)

            Image(systemName: "chevron.forward")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Color.appTextSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, 10)
        .frame(minHeight: 68)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Reports") {
    NavigationStack {
        AdminReportsView(viewModel: .init(service: MockAdminContentService()))
    }
}

#Preview("Reports – Dark") {
    NavigationStack {
        AdminReportsView(viewModel: .init(service: MockAdminContentService()))
    }
    .preferredColorScheme(.dark)
}
