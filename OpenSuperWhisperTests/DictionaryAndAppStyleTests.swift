import XCTest
@testable import OpenSuperWhisper

final class DictationDictionaryTests: XCTestCase {
    private let dictionary = DictationDictionary(entries: DictationDictionary.starterEntries)

    func testStarterListContainsTheProjectTerms() {
        let written = DictationDictionary.starterEntries.map(\.written)
        XCTAssertEqual(written, ["GitHub", "TypeScript", "Postgres", "Kubernetes"])
    }

    func testReplacesSpokenFormsIgnoringCaseAndSeparators() {
        XCTAssertEqual(dictionary.apply(to: "das git hub ticket"), "das GitHub ticket")
        XCTAssertEqual(dictionary.apply(to: "Git-Hub ist fertig"), "GitHub ist fertig")
        XCTAssertEqual(dictionary.apply(to: "Type Script code"), "TypeScript code")
        XCTAssertEqual(dictionary.apply(to: "in post gres."), "in Postgres.")
        XCTAssertEqual(dictionary.apply(to: "öffne kuber netes bitte"), "öffne Kubernetes bitte")
    }

    func testOnlyReplacesWholeWords() {
        XCTAssertEqual(dictionary.apply(to: "die githubber kommen"), "die githubber kommen")
        XCTAssertEqual(dictionary.apply(to: "legit hub"), "legit hub")
    }

    func testIsIdempotent() {
        let once = dictionary.apply(to: "git hub und type script in kuber netes")
        XCTAssertEqual(once, "GitHub und TypeScript in Kubernetes")
        XCTAssertEqual(dictionary.apply(to: once), once)
    }

    func testRecognitionHintCombinesTermsWithUserPrompt() {
        XCTAssertEqual(
            dictionary.recognitionPrompt(userPrompt: ""),
            "GitHub, TypeScript, Postgres, Kubernetes."
        )
        XCTAssertEqual(
            dictionary.recognitionPrompt(userPrompt: "Interne Begriffe."),
            "Interne Begriffe. GitHub, TypeScript, Postgres, Kubernetes."
        )
        XCTAssertEqual(DictationDictionary(entries: []).recognitionPrompt(userPrompt: "x"), "x")
    }

    func testIgnoresIncompleteEntriesAndSurvivesStorageRoundTrip() throws {
        let entries = [DictionaryEntry(spoken: "", written: "Leer"), DictionaryEntry(spoken: "kuh bernetes", written: "Kubernetes")]
        let data = try JSONEncoder().encode(entries)
        let decoded = try JSONDecoder().decode([DictionaryEntry].self, from: data)
        let dictionary = DictationDictionary(entries: decoded)
        XCTAssertEqual(dictionary.apply(to: "kuh bernetes cluster"), "Kubernetes cluster")
        XCTAssertEqual(dictionary.recognitionPrompt(userPrompt: ""), "Kubernetes.")
    }
}

final class AppStyleTests: XCTestCase {
    private let rules = AppStyleRules(overrides: [:])

    func testDefaultMapping() {
        XCTAssertEqual(rules.style(for: "com.apple.Terminal"), .light)
        XCTAssertEqual(rules.style(for: "com.mitchellh.ghostty"), .light)
        XCTAssertEqual(rules.style(for: "com.googlecode.iterm2"), .light)
        XCTAssertEqual(rules.style(for: "com.todesktop.230313mzl4w4u92"), .light)
        XCTAssertEqual(rules.style(for: "com.jetbrains.intellij"), .light)
        XCTAssertEqual(rules.style(for: "com.apple.mail"), .formal)
        XCTAssertEqual(rules.style(for: "com.microsoft.Outlook"), .formal)
        XCTAssertEqual(rules.style(for: "com.tinyspeck.slackmacgap"), .casual)
        XCTAssertEqual(rules.style(for: "net.whatsapp.WhatsApp"), .casual)
        XCTAssertEqual(rules.style(for: "com.example.unknown"), .standard)
        XCTAssertEqual(rules.style(for: nil), .standard)
    }

    func testUserOverrideWins() {
        let rules = AppStyleRules(overrides: ["com.tinyspeck.slackmacgap": .formal, "com.example.notes": .light])
        XCTAssertEqual(rules.style(for: "com.tinyspeck.slackmacgap"), .formal)
        XCTAssertEqual(rules.style(for: "com.example.notes"), .light)
    }

    func testEachStyleExtendsTheBaseInstructions() {
        for style in SmoothingStyle.allCases {
            XCTAssertTrue(style.instructions.hasPrefix(DictationSmoother.instructions))
        }
        XCTAssertTrue(SmoothingStyle.light.instructions.contains("Befehle"))
        XCTAssertTrue(SmoothingStyle.formal.instructions.contains("förmlich"))
        XCTAssertTrue(SmoothingStyle.casual.instructions.contains("locker"))
    }
}

private final class RecordingEngine: TextSmoothingEngine {
    private(set) var receivedInstructions: [String] = []
    func smooth(_ text: String, instructions: String) async throws -> String {
        receivedInstructions.append(instructions)
        return text
    }
}

final class SmootherStyleAndDictionaryTests: XCTestCase {
    func testPassesStyleInstructionsAndAppliesDictionaryAroundTheModel() async {
        let engine = RecordingEngine()
        let smoother = DictationSmoother(
            engine: engine,
            timeout: 2,
            style: .light,
            dictionary: DictationDictionary(entries: DictationDictionary.starterEntries)
        )

        let result = await smoother.smooth("starte git hub in kuber netes")

        XCTAssertEqual(engine.receivedInstructions, [SmoothingStyle.light.instructions])
        XCTAssertEqual(result, "starte GitHub in Kubernetes.")
    }

    func testDictionaryAppliesEvenWhenSmoothingIsOff() async {
        let smoother = DictationSmoother(
            engine: nil,
            timeout: 2,
            style: .standard,
            dictionary: DictationDictionary(entries: DictationDictionary.starterEntries)
        )
        let result = await smoother.smooth("das type script ticket")
        XCTAssertEqual(result, "das TypeScript ticket")
    }
}
