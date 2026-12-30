//
//  AdminReportsViewModel.swift
//  Apollio
//
//  Created by Zahra on 20/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminReportsViewModel {
    var tab: ReportTab = .open

    private(set) var reports: [ManagedReport] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false

    private let service: any AdminContentService

    init(service: any AdminContentService) {
        self.service = service
    }

    var openCount: Int { reports.filter { !$0.isResolved }.count }

    /// The reports of the chosen tab, open ones first by the order they came in.
    var visibleReports: [ManagedReport] {
        reports.filter { tab == .open ? !$0.isResolved : $0.isResolved }
    }

    /// "Open (12)" and "Resolved"
    func title(for tab: ReportTab) -> String {
        switch tab {
        case .open:     L("Open (\(openCount))")
        case .resolved: L("Resolved")
        }
    }

    var emptyTitle: String {
        tab == .open ? "No Open Reports" : "No Resolved Reports"
    }

    func load() async {
        isLoading = reports.isEmpty
        defer { isLoading = false }

        do {
            reports = try await service.fetchReports()
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }
}
