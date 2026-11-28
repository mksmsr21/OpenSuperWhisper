import Foundation

/// Turns a user's correction of a transcription into dictionary suggestions.
/// Neighbouring changed words become one phrase ("die Tat" -> "das Diktat"),
/// so a grammar fix of a single function word never becomes a global rule.
enum CorrectionSuggester {
    private static let maximumPhraseWords = 3
    private static let functionWords: Set<String> = [
        "der", "die", "das", "den", "dem", "des", "ein", "eine", "einen", "einem", "einer", "eines",
        "und", "oder", "aber", "doch", "ja", "nein", "nicht", "auch", "so", "dass", "wenn", "als", "wie",
        "ich", "du", "er", "sie", "es", "wir", "ihr", "mich", "dich", "sich", "uns", "euch", "mir", "dir",
        "in", "im", "an", "am", "auf", "aus", "bei", "mit", "nach", "von", "vom", "zu", "zum", "zur", "für", "um",
        "ist", "sind", "war", "hat", "habe", "haben", "wird", "werden",
        "the", "a", "an", "and", "or", "to", "of", "in", "on", "is", "it",
    ]

    static func suggestions(original: String, corrected: String, existing: [DictionaryEntry] = []) -> [DictionaryEntry] {
        let old = tokens(original)
        let new = tokens(corrected)
        let known = Set(existing.map { normalize($0.spoken) + "\u{1}" + $0.written })

        return changedRuns(old.map(\.normalized), new.map(\.normalized)).compactMap { run in
            let oldRun = old[run.old]
            let newRun = new[run.new]
            guard !oldRun.isEmpty, !newRun.isEmpty,
                  oldRun.count <= maximumPhraseWords, newRun.count <= maximumPhraseWords,
                  !oldRun.allSatisfy({ functionWords.contains($0.normalized) }) else { return nil }
            let spoken = oldRun.map(\.normalized).joined(separator: " ")
            let written = newRun.map(\.trimmed).joined(separator: " ")
            guard !known.contains(spoken + "\u{1}" + written) else { return nil }
            return DictionaryEntry(spoken: spoken, written: written)
        }
    }

    private struct Token {
        let trimmed: String
        let normalized: String
    }

    private static let edgePunctuation = CharacterSet.punctuationCharacters.subtracting(CharacterSet(charactersIn: "-"))
        .union(.symbols)

    private static func tokens(_ text: String) -> [Token] {
        text.split(whereSeparator: \.isWhitespace).compactMap { raw in
            let trimmed = String(raw).trimmingCharacters(in: edgePunctuation)
            guard !trimmed.isEmpty else { return nil }
            return Token(trimmed: trimmed, normalized: normalize(trimmed))
        }
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased().trimmingCharacters(in: edgePunctuation.union(.whitespaces))
    }

    /// Index ranges of the stretches between the words both texts share (LCS alignment).
    private static func changedRuns(_ a: [String], _ b: [String]) -> [(old: Range<Int>, new: Range<Int>)] {
        var lengths = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                lengths[i][j] = a[i] == b[j] ? lengths[i + 1][j + 1] + 1 : max(lengths[i + 1][j], lengths[i][j + 1])
            }
        }

        var runs: [(Range<Int>, Range<Int>)] = []
        var i = 0, j = 0, runStartA = 0, runStartB = 0
        func closeRun() {
            if runStartA < i || runStartB < j { runs.append((runStartA..<i, runStartB..<j)) }
        }
        while i < a.count && j < b.count {
            if a[i] == b[j] {
                closeRun()
                i += 1; j += 1
                runStartA = i; runStartB = j
            } else if lengths[i + 1][j] >= lengths[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        i = a.count; j = b.count
        closeRun()
        return runs
    }
}
