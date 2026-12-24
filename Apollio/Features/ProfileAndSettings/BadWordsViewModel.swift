//
//  BadWordsViewModel.swift
//  Apollio
//
//  Created by Zahra on 12/12/2026.
//

import Foundation
import Observation

@Observable
@MainActor
final class BadWordsViewModel {
    /// One word per line.
    var text = ""

    private(set) var isSaving = false
    private(set) var loadFailed = false
    private(set) var saveError: String?
    /// True after saving: the view shows "Saved" and then goes back.
    var didSave = false

    private let service: any AdminSettingsService
    private var hasLoaded = false

    init(service: any AdminSettingsService) {
        self.service = service
    }

    func load() async {
        guard !hasLoaded else { return }
        do {
            let words = try await service.fetchBadWords()
            text = words.joined(separator: "\n")
            WordFilterStore.shared.update(words: words)
            hasLoaded = true
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    func save() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }

        do {
            let words = Self.words(from: text)
            try await service.saveBadWords(words)
            // The word filter and every screen that hides words use the new list straight away.
            WordFilterStore.shared.update(words: words)
            saveError = nil
            didSave = true
        } catch {
            saveError = (error as? LocalizedError)?.errorDescription ?? L("Something went wrong. Please try again.")
        }
    }

    /// Splits the text into words: no empty lines, no spaces around, no repeats (capital letters don't matter).
    static func words(from text: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let word = line.trimmingCharacters(in: .whitespaces)
            guard !word.isEmpty, seen.insert(word.lowercased()).inserted else { continue }
            result.append(word)
        }
        return result
    }
}
