//
//  WordFilter.swift
//  Apollio
//
//  Created by Zahra on 21/12/2026.
//
//  The "word filter": finds the words from the bad words list inside any text (a quiz title,
//  a question, a challenge name, a username...). It is NOT machine learning. It is a careful
//  word search, and it also catches the usual tricks:
//
//      capital letters      DuMb  → found
//      repeated letters     duuumb → found
//      numbers and symbols  d0mb, dum8 (0→o, 1→i, 3→e, 4→a, 5→s, 7→t, @→a, $→s)
//      spaces or dots       d u m b, d.u.m.b → found
//      Arabic               small marks (tashkeel) and the different forms of alef, yaa, haa are ignored
//
//  It only matches WHOLE words, so a bad word hidden inside a harmless word is not flagged.
//
//  WordFilter(words:)            the logic (works anywhere, no screen needed)
//  WordFilterStore.shared        the bad words list the whole app uses
//  masked("some text")           the text with bad words shown as stars: dumb → ****
//

import Foundation
import Observation

// MARK: - Result

/// A bad word found in a text.
nonisolated struct WordMatch: Hashable, Sendable {
    /// The word from the bad words list.
    let word: String
    /// Where it was found: positions in the text (end is not included).
    let start: Int
    let end: Int
}

// MARK: - The filter

nonisolated struct WordFilter: Sendable {
    /// A letter that must appear `count` times in a row (or more, because people repeat letters).
    private nonisolated struct Run: Sendable {
        let letter: Unicode.Scalar
        let count: Int
    }

    private nonisolated struct Entry: Sendable {
        let word: String
        let runs: [Run]
    }

    private let entries: [Entry]
    /// Stands for a mark that is ignored (Arabic tashkeel, tatweel).
    private static let ignored = Unicode.Scalar(UInt8(0))

    init(words: [String]) {
        var result: [Entry] = []
        for word in words {
            let letters = Self.normalize(word).filter { $0 != Self.ignored && Self.isLetterOrDigit($0) }
            guard letters.count >= 2 else { continue }

            var runs: [Run] = []
            for letter in letters {
                if let last = runs.last, last.letter == letter {
                    runs[runs.count - 1] = Run(letter: letter, count: last.count + 1)
                } else {
                    runs.append(Run(letter: letter, count: 1))
                }
            }
            result.append(Entry(word: word, runs: runs))
        }
        entries = result
    }

    var isEmpty: Bool { entries.isEmpty }

    // MARK: Finding

    /// Every bad word found in the text.
    func matches(in text: String) -> [WordMatch] {
        guard !entries.isEmpty, !text.isEmpty else { return [] }

        let original = Array(text.unicodeScalars)
        let normalized = Self.normalize(text)
        var found: [WordMatch] = []

        for entry in entries {
            guard let first = entry.runs.first else { continue }
            var start = 0
            while start < normalized.count {
                defer { start += 1 }
                guard normalized[start] == first.letter else { continue }
                // A bad word starts at the beginning of a word.
                if start > 0, Self.isLetterOrDigit(original[start - 1]) || normalized[start - 1] == Self.ignored { continue }

                if let end = Self.matchEnd(of: entry.runs, in: normalized, original: original, from: start) {
                    found.append(WordMatch(word: entry.word, start: start, end: end))
                }
            }
        }
        return found.sorted { $0.start < $1.start }
    }

    func containsBadWord(_ text: String) -> Bool {
        !matches(in: text).isEmpty
    }

    func containsBadWord(inAny texts: [String]) -> Bool {
        texts.contains { containsBadWord($0) }
    }

    /// The text with every bad word replaced by stars: "you are dumb" → "you are ****".
    func censored(_ text: String) -> String {
        let found = matches(in: text)
        guard !found.isEmpty else { return text }

        var scalars = Array(text.unicodeScalars)
        for match in found {
            for index in match.start..<min(match.end, scalars.count) {
                scalars[index] = "*"
            }
        }
        var result = String.UnicodeScalarView()
        result.append(contentsOf: scalars)
        return String(result)
    }

    // MARK: Matching one word

    /// Tries to match all the runs of a word starting at `start`. Returns where the word ends.
    private static func matchEnd(of runs: [Run], in text: [Unicode.Scalar], original: [Unicode.Scalar], from start: Int) -> Int? {
        var index = start

        for (runNumber, run) in runs.enumerated() {
            // Between two letters one space or symbol is allowed ("d u m b").
            if runNumber > 0, index < text.count, isSeparator(original[index], text[index]) {
                index += 1
            }

            var count = 0
            while index < text.count {
                if text[index] == ignored {
                    index += 1
                } else if text[index] == run.letter {
                    count += 1
                    index += 1
                } else if count > 0, count < run.count,
                          isSeparator(original[index], text[index]),
                          index + 1 < text.count, text[index + 1] == run.letter {
                    index += 1     // "a.s.s"
                } else {
                    break
                }
            }
            if count < run.count { return nil }
        }

        // Marks that belong to the last letter.
        while index < text.count, text[index] == ignored { index += 1 }

        // A bad word ends at the end of a word.
        if index < text.count, isLetterOrDigit(original[index]) { return nil }
        return index
    }

    // MARK: Cleaning the text

    private static func isLetterOrDigit(_ scalar: Unicode.Scalar) -> Bool {
        CharacterSet.alphanumerics.contains(scalar)
    }

    private static func isSeparator(_ original: Unicode.Scalar, _ normalized: Unicode.Scalar) -> Bool {
        normalized != ignored && !isLetterOrDigit(original)
    }

    /// One scalar in, one scalar out, so positions stay the same as in the original text.
    private static func normalize(_ text: String) -> [Unicode.Scalar] {
        text.unicodeScalars.map { normalize($0) }
    }

    private static func normalize(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        switch scalar.value {
        case 0x064B...0x065F, 0x0670, 0x0640: return ignored            // Arabic marks and tatweel
        case 0x0622, 0x0623, 0x0625, 0x0671:  return "\u{0627}"         // آ أ إ ٱ → ا
        case 0x0649, 0x0626:                  return "\u{064A}"         // ى ئ → ي
        case 0x0629:                          return "\u{0647}"         // ة → ه
        case 0x0624:                          return "\u{0648}"         // ؤ → و
        default: break
        }

        switch scalar {
        case "0": return "o"
        case "1": return "i"
        case "3": return "e"
        case "4": return "a"
        case "5": return "s"
        case "7": return "t"
        case "@": return "a"
        case "$": return "s"
        default:
            return String(scalar).lowercased().unicodeScalars.first ?? scalar
        }
    }
}

// MARK: - The list the whole app uses

/// The current bad words list, in one place. The admin's Bad Words screen updates it, and every screen
/// that shows a player's text can ask for the censored version with `masked(...)`.
@Observable
@MainActor
final class WordFilterStore {
    static let shared = WordFilterStore()

    private(set) var words: [String] = []
    private(set) var filter = WordFilter(words: [])

    private init() {}

    func update(words: [String]) {
        self.words = words
        filter = WordFilter(words: words)
    }

    /// Reads the list from the settings service (call it once when the app starts).
    func load(from service: any AdminSettingsService) async {
        if let words = try? await service.fetchBadWords() {
            update(words: words)
        }
    }
}

/// The text with the bad words shown as stars: masked("you are dumb") → "you are ****".
/// Screens that call it redraw by themselves when the bad words list changes.
@MainActor
func masked(_ text: String) -> String {
    WordFilterStore.shared.filter.censored(text)
}
