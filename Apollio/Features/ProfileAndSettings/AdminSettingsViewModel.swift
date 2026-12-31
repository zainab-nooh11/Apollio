//
//  AdminSettingsViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class AdminSettingsViewModel {
    private(set) var profile: AdminProfile?
    private(set) var badWordCount = 0
    private(set) var loadFailed = false

    private let service: any AdminSettingsService

    init(service: any AdminSettingsService) {
        self.service = service
    }

    /// "24 words" (and the Arabic way of counting words)
    var badWordsText: String {
        let count = badWordCount
        if Localizer.shared.language == .arabic {
            switch count {
            case 1:       return "كلمة واحدة"
            case 2:       return "كلمتان"
            case 3...10:  return "\(count) كلمات"
            default:      return "\(count) كلمة"
            }
        }
        return L("\(count) word\(count == 1 ? "" : "s")")
    }

    func load() async {
        do {
            profile = try await service.fetchProfile()
            badWordCount = try await service.fetchBadWords().count
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }
}
