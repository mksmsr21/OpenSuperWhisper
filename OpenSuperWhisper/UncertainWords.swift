import Foundation

/// Words Whisper was unsure about, assembled from token probabilities.
enum UncertainWords {
    struct Token {
        let text: String
        let probability: Float
    }

    static let threshold: Float = 0.5
    private static let minimumLetters = 3

    /// Tokens starting with a space begin a new word; a word is as uncertain as its weakest token.
    static func uncertain(in tokens: [Token]) -> [String] {
        var words: [(text: String, probability: Float)] = []
        for token in tokens {
            if token.text.hasPrefix(" ") || words.isEmpty {
                words.append((token.text, token.probability))
            } else {
                words[words.count - 1].text += token.text
                words[words.count - 1].probability = min(words[words.count - 1].probability, token.probability)
            }
        }
        return words.compactMap { word in
            let cleaned = word.text.lowercased().trimmingCharacters(in: CharacterSet.letters.inverted)
            guard word.probability < threshold,
                  cleaned.unicodeScalars.filter(CharacterSet.letters.contains).count >= minimumLetters else { return nil }
            return cleaned
        }
    }
}

/// Counts uncertain words across dictations; repeated ones become dictionary candidates.
/// Everything stays in the app's own preferences.
final class UncertainWordTracker {
    static let shared = UncertainWordTracker(defaults: .standard)

    struct Candidate: Equatable, Identifiable {
        let word: String
        let count: Int
        var id: String { word }
    }

    static let minimumOccurrences = 2
    private let defaults: UserDefaults
    private let countsKey = "uncertainWordCounts"
    private let ignoredKey = "uncertainWordsIgnored"

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    private var counts: [String: Int] {
        get { defaults.dictionary(forKey: countsKey) as? [String: Int] ?? [:] }
        set { defaults.set(newValue, forKey: countsKey) }
    }

    private var ignored: Set<String> {
        get { Set(defaults.stringArray(forKey: ignoredKey) ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: ignoredKey) }
    }

    func record(_ words: [String]) {
        guard !words.isEmpty else { return }
        var updated = counts
        for word in Set(words) where !ignored.contains(word) {
            updated[word, default: 0] += 1
        }
        counts = updated
    }

    func ignore(_ word: String) {
        ignored.insert(word)
        var updated = counts
        updated[word] = nil
        counts = updated
    }

    func candidates(known: [DictionaryEntry]) -> [Candidate] {
        let squash = { (text: String) in text.lowercased().filter { $0.isLetter || $0.isNumber } }
        let knownForms = Set(known.flatMap { [squash($0.spoken), squash($0.written)] })
        return counts
            .filter { $0.value >= Self.minimumOccurrences && !knownForms.contains(squash($0.key)) && !ignored.contains($0.key) }
            .map { Candidate(word: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.word < $1.word }
    }
}
