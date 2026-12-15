//
//  ChallengeSettingsViewModel.swift
//  Apollio
//
//  Created by Zainab Nooh on 11/12/2026.
//

import Foundation
import Observation

@Observable
final class ChallengeSettingsViewModel {
    enum Action { case saveDraft, openLobby }

    /// The quiz and identity of the challenge. Settings below are applied on save.
    private(set) var challenge: Challenge

    /// Only real edits react. A field showing an error is re-checked as the user types.
    var name: String {
        didSet {
            guard name != oldValue else { return }
            if nameError != nil { nameError = Self.nameMessage(for: name) }
        }
    }
    var maxPlayersText: String {
        didSet {
            guard maxPlayersText != oldValue else { return }
            // Digits only, at most 2, so the field can't hold anything invalid to type.
            // (Assigning inside didSet doesn't trigger didSet again.)
            let digits = String(maxPlayersText.filter(\.isNumber).prefix(2))
            if digits != maxPlayersText { maxPlayersText = digits }
            if maxPlayersError != nil { maxPlayersError = Self.maxPlayersMessage(for: maxPlayersText) }
        }
    }
    var visibility: ContentVisibility

    private(set) var nameError: String?
    private(set) var maxPlayersError: String?
    private(set) var errorMessage: String?
    /// The action in progress, so only its button shows a spinner.
    private(set) var activeAction: Action?

    private let service: any ChallengeService

    init(challenge: Challenge, service: any ChallengeService) {
        self.challenge = challenge
        self.service = service
        name = challenge.name
        maxPlayersText = String(challenge.maxPlayers)
        visibility = challenge.visibility
    }

    var isBusy: Bool { activeAction != nil }
    var isEditingDraft: Bool { !challenge.isNew }
    var playerRangeText: String { "\(Challenge.playerLimits.lowerBound)–\(Challenge.playerLimits.upperBound) players, not counting you" }

    /// "Bahrain History · 12 questions · 20 s per question"
    /// "12 questions · 20s each" (the category is shown on its own line).
    var quizDetails: String {
        let time = challenge.secondsPerQuestion.map { "\($0)s each" } ?? "No time limit"
        return "\(challenge.questionCountText) · \(time)"
    }

    func changeQuiz(to quiz: Quiz, categoryName: String) {
        challenge.use(quiz, categoryName: categoryName)
        errorMessage = nil
    }

    /// Validates and saves. Returns the saved challenge, or nil when validation or saving failed.
    func perform(_ action: Action) async -> Challenge? {
        guard !isBusy else { return nil }
        errorMessage = nil
        nameError = Self.nameMessage(for: name)
        maxPlayersError = Self.maxPlayersMessage(for: maxPlayersText)
        guard nameError == nil, maxPlayersError == nil, let maxPlayers = Int(maxPlayersText) else { return nil }

        var updated = challenge
        updated.name = InputValidator.trimmed(name)
        updated.maxPlayers = maxPlayers
        updated.visibility = visibility

        activeAction = action
        defer { activeAction = nil }
        do {
            let saved = switch action {
            case .saveDraft: try await service.saveDraft(updated)
            case .openLobby: try await service.openLobby(updated)
            }
            challenge = saved
            return saved
        } catch ServiceError.permissionDenied {
            errorMessage = "This quiz can't be hosted anymore. It may have been unpublished or removed. Choose another quiz."
        } catch {
            errorMessage = error.localizedDescription
        }
        return nil
    }

    // MARK: Validation (Figma: ChallengeSettings-Error)

    static func nameMessage(for value: String) -> String? {
        let name = InputValidator.trimmed(value)
        if name.isEmpty { return "Challenge name is required" }
        if name.count > Challenge.maximumNameLength {
            return "Use \(Challenge.maximumNameLength) characters or fewer"
        }
        return nil
    }

    static func maxPlayersMessage(for value: String) -> String? {
        guard let number = Int(value), Challenge.playerLimits.contains(number) else {
            return "Enter a number between \(Challenge.playerLimits.lowerBound) and \(Challenge.playerLimits.upperBound)"
        }
        return nil
    }
}
