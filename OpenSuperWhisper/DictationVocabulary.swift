import Foundation

struct DictionaryEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var spoken: String
    var written: String

    init(spoken: String, written: String) {
        self.spoken = spoken
        self.written = written
    }
}

/// User terms: a hint for recognition and replacements applied to the recognized text.
struct DictationDictionary {
    static let starterEntries = [
        DictionaryEntry(spoken: "git hub", written: "GitHub"),
        DictionaryEntry(spoken: "type script", written: "TypeScript"),
        DictionaryEntry(spoken: "post gres", written: "Postgres"),
        DictionaryEntry(spoken: "kuber netes", written: "Kubernetes"),
    ]

    private let entries: [DictionaryEntry]
    private let patterns: [(NSRegularExpression, String)]

    init(entries: [DictionaryEntry]) {
        self.entries = entries.filter {
            !$0.written.trimmingCharacters(in: .whitespaces).isEmpty
                && !$0.spoken.trimmingCharacters(in: .whitespaces).isEmpty
        }
        patterns = self.entries
            .sorted { $0.spoken.count > $1.spoken.count }
            .compactMap { entry in
                // Spoken words may arrive separated by spaces, hyphens or nothing at all.
                let words = entry.spoken.split(whereSeparator: { $0.isWhitespace || $0 == "-" })
                    .map { NSRegularExpression.escapedPattern(for: String($0)) }
                let pattern = "(?<![\\p{L}\\p{N}])" + words.joined(separator: "[\\s-]*") + "(?![\\p{L}\\p{N}])"
                guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
                return (regex, NSRegularExpression.escapedTemplate(for: entry.written))
            }
    }

    static func current() -> DictationDictionary {
        DictationDictionary(entries: AppPreferences.shared.dictionaryEntries)
    }

    func apply(to text: String) -> String {
        patterns.reduce(text) { result, item in
            item.0.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: item.1
            )
        }
    }

    /// Whisper's initial prompt biases recognition towards the spelling of these terms.
    func recognitionPrompt(userPrompt: String) -> String {
        let prompt = userPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entries.isEmpty else { return prompt }
        let terms = entries.map(\.written).joined(separator: ", ") + "."
        return prompt.isEmpty ? terms : "\(prompt) \(terms)"
    }
}

enum SmoothingStyle: String, CaseIterable, Codable, Identifiable {
    case light
    case standard
    case formal
    case casual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Light (code, terminal)"
        case .standard: return "Standard"
        case .formal: return "Formal (mail)"
        case .casual: return "Casual (chat)"
        }
    }

    var instructions: String {
        let base = DictationSmoother.instructions
        switch self {
        case .standard:
            return base
        case .light:
            return base + """

                Ziel ist ein Terminal oder Code-Editor: nur leicht glätten. Fachbegriffe, Dateinamen, Pfade, Befehle, \
                Code und die Schreibweise von Bezeichnern exakt so lassen, nichts umformulieren.
                """
        case .formal:
            return base + """

                Ziel ist eine E-Mail: förmlich und höflich, vollständige Sätze, die Anrede so lassen wie diktiert.
                """
        case .casual:
            return base + """

                Ziel ist ein Chat: locker und kurz, umgangssprachliche Wörter beibehalten.
                """
        }
    }

    /// Formal and casual rewording may introduce a few more words than pure cleanup.
    var allowedNewWordsDivisor: Int {
        switch self {
        case .light: return 10
        case .standard: return 7
        case .formal, .casual: return 4
        }
    }
}

/// Picks the smoothing style from the app that receives the dictation.
struct AppStyleRules {
    static let defaults: [String: SmoothingStyle] = [
        "com.apple.Terminal": .light,
        "com.mitchellh.ghostty": .light,
        "com.googlecode.iterm2": .light,
        "dev.warp.Warp-Stable": .light,
        "com.microsoft.VSCode": .light,
        "com.todesktop.230313mzl4w4u92": .light,
        "dev.zed.Zed": .light,
        "com.apple.dt.Xcode": .light,
        "com.apple.mail": .formal,
        "com.microsoft.Outlook": .formal,
        "com.readdle.SparkDesktop": .formal,
        "com.tinyspeck.slackmacgap": .casual,
        "net.whatsapp.WhatsApp": .casual,
        "com.apple.MobileSMS": .casual,
        "ru.keepcoder.Telegram": .casual,
        "org.whispersystems.signal-desktop": .casual,
        "com.microsoft.teams2": .casual,
        "com.hnc.Discord": .casual,
    ]
    static let defaultPrefixes: [(String, SmoothingStyle)] = [("com.jetbrains.", .light)]

    let overrides: [String: SmoothingStyle]

    static func current() -> AppStyleRules {
        AppStyleRules(overrides: AppPreferences.shared.appStyleOverrides)
    }

    func style(for bundleIdentifier: String?) -> SmoothingStyle {
        guard let bundleIdentifier else { return .standard }
        if let style = overrides[bundleIdentifier] ?? Self.defaults[bundleIdentifier] { return style }
        return Self.defaultPrefixes.first { bundleIdentifier.hasPrefix($0.0) }?.1 ?? .standard
    }
}
