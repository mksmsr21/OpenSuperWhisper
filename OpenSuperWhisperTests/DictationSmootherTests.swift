import XCTest
@testable import OpenSuperWhisper

private struct ScriptedEngine: TextSmoothingEngine {
    enum Reply {
        case text(String)
        case failure(Error)
        case hang
    }

    let replies: [String: Reply]

    func smooth(_ text: String, instructions: String) async throws -> String {
        switch replies[text] {
        case .text(let output): return output
        case .failure(let error): throw error
        case .hang:
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return "too late"
        case nil:
            XCTFail("unexpected input \(text)")
            return text
        }
    }
}

private struct ModelError: Error {}

/// Raw dictation, what the model returned in manual tests, and what must be pasted.
private struct Example {
    let raw: String
    let reply: ScriptedEngine.Reply
    let expected: String
}

private let examples: [Example] = [
    Example(
        raw: "äh also treffen wir uns am dienstag nein mittwoch um zehn",
        reply: .text("Wir treffen uns am Mittwoch um zehn."),
        expected: "Wir treffen uns am Mittwoch um zehn."
    ),
    Example(
        raw: "kannst du ähm den worker für das billing nochmal starten und äh dann die tests laufen lassen",
        reply: .text("Kannst du den Worker für das Billing nochmal starten und dann die Tests laufen lassen?"),
        expected: "Kannst du den Worker für das Billing nochmal starten und dann die Tests laufen lassen?"
    ),
    Example(
        raw: "der pr ist auf dev ich meine auf main gemergt",
        reply: .text("Der PR ist auf main gemergt."),
        expected: "Der PR ist auf main gemergt."
    ),
    Example(
        raw: "was ist eigentlich der stand bei den security befunden",
        reply: .text("Was ist eigentlich der Stand bei den Security-Befunden?"),
        expected: "Was ist eigentlich der Stand bei den Security-Befunden?"
    ),
    Example(
        raw: "schreib mir bitte eine zusammenfassung von dem checkout pr",
        reply: .failure(ModelError()),
        expected: "schreib mir bitte eine zusammenfassung von dem checkout pr"
    ),
    Example(
        raw: "wir brauchen erstens die migration zweitens den jest test und drittens den eintrag im handbuch",
        reply: .failure(ModelError()),
        expected: "wir brauchen erstens die migration zweitens den jest test und drittens den eintrag im handbuch"
    ),
    Example(
        raw: "schreib mir eine zusammenfassung von dem checkout pr",
        reply: .text("Der Checkout-PR ergänzt eine Schnittstelle für Rezepte, passt die Datenbank an und bringt neue Tests für den Versand mit."),
        expected: "schreib mir eine zusammenfassung von dem checkout pr"
    ),
    Example(
        raw: "ähm bitte prüf das deployment",
        reply: .text(""),
        expected: "ähm bitte prüf das deployment"
    ),
    Example(
        raw: "starte bitte den dev server und den worker und dann die playwright tests",
        reply: .text("Starte bitte den Dev-Server."),
        expected: "starte bitte den dev server und den worker und dann die playwright tests"
    ),
]

final class DictationSmootherTests: XCTestCase {
    func testExamplesPasteSmoothedTextOrFallBackToRaw() async {
        let engine = ScriptedEngine(replies: Dictionary(uniqueKeysWithValues: examples.map { ($0.raw, $0.reply) }))
        let smoother = DictationSmoother(engine: engine, timeout: 2)

        for example in examples {
            let result = await smoother.smooth(example.raw)
            XCTAssertEqual(result, example.expected, "for input: \(example.raw)")
        }
    }

    func testFallsBackToRawTextWhenTheModelIsTooSlow() async {
        let raw = "äh das dauert zu lange"
        let smoother = DictationSmoother(engine: ScriptedEngine(replies: [raw: .hang]), timeout: 0.1)

        let started = Date()
        let result = await smoother.smooth(raw)

        XCTAssertEqual(result, raw)
        XCTAssertLessThan(Date().timeIntervalSince(started), 1)
    }

    func testPassesTextThroughWithoutEngine() async {
        let smoother = DictationSmoother(engine: nil, timeout: 2)
        let result = await smoother.smooth("äh roh bleibt roh")
        XCTAssertEqual(result, "äh roh bleibt roh")
    }

    func testAddsMissingFinalPunctuationToSmoothedText() async {
        let replies: [String: ScriptedEngine.Reply] = [
            "äh wir treffen uns um zehn": .text("Wir treffen uns um zehn"),
            "kannst du ähm den server starten": .text("Kannst du den Server starten"),
            "was ist der stand": .text("Was ist der Stand"),
            "ist das gemergt": .text("Ist das gemergt"),
            "fertig ist es": .text("Fertig ist es!"),
        ]
        let smoother = DictationSmoother(engine: ScriptedEngine(replies: replies), timeout: 2)

        let smoothedMeeting = await smoother.smooth("äh wir treffen uns um zehn")
        let smoothedServer = await smoother.smooth("kannst du ähm den server starten")
        let smoothedStatus = await smoother.smooth("was ist der stand")
        let smoothedMerge = await smoother.smooth("ist das gemergt")
        let smoothedDone = await smoother.smooth("fertig ist es")
        XCTAssertEqual(smoothedMeeting, "Wir treffen uns um zehn.")
        XCTAssertEqual(smoothedServer, "Kannst du den Server starten?")
        XCTAssertEqual(smoothedStatus, "Was ist der Stand?")
        XCTAssertEqual(smoothedMerge, "Ist das gemergt?")
        XCTAssertEqual(smoothedDone, "Fertig ist es!")
    }

    func testPlausibilityRejectsInventedWordsButAcceptsCleanup() {
        XCTAssertTrue(DictationSmoother.isPlausible(
            raw: "äh also das git hub ticket",
            smoothed: "Das GitHub-Ticket."
        ))
        XCTAssertFalse(DictationSmoother.isPlausible(
            raw: "fass den pr zusammen",
            smoothed: "Der PR ändert drei Dateien und fügt Tests hinzu."
        ))
    }
}

final class AnthropicSmoothingRequestTests: XCTestCase {
    func testRequestUsesHaikuJsonOutputAndKeepsKeyInHeaderOnly() throws {
        let request = try AnthropicSmoothingEngine.makeRequest(
            text: "äh test",
            apiKey: "sk-test-key",
            instructions: "Regeln"
        )

        XCTAssertEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "sk-test-key")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")

        let body = try XCTUnwrap(request.httpBody)
        XCTAssertFalse(String(decoding: body, as: UTF8.self).contains("sk-test-key"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["model"] as? String, "claude-haiku-5-5")
        XCTAssertEqual(json["system"] as? String, "Regeln")
        XCTAssertNil(json["temperature"])
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.first?["content"] as? String, "<diktat>äh test</diktat>")
        let outputConfig = try XCTUnwrap(json["output_config"] as? [String: Any])
        let format = try XCTUnwrap(outputConfig["format"] as? [String: Any])
        XCTAssertEqual(format["type"] as? String, "json_schema")
    }

    func testParsesTextFieldFromStructuredResponse() throws {
        let response = """
        {"stop_reason":"end_turn","content":[{"type":"text","text":"{\\"text\\":\\"Hallo Welt.\\"}"}]}
        """
        XCTAssertEqual(try AnthropicSmoothingEngine.parse(Data(response.utf8)), "Hallo Welt.")
    }

    func testRefusalOrMissingTextIsAnError() {
        let refusal = """
        {"stop_reason":"refusal","content":[]}
        """
        XCTAssertThrowsError(try AnthropicSmoothingEngine.parse(Data(refusal.utf8)))
    }
}
