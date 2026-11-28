import XCTest
@testable import OpenSuperWhisper

final class CorrectionSuggesterTests: XCTestCase {
    private func suggestions(_ original: String, _ corrected: String) -> [String] {
        CorrectionSuggester.suggestions(original: original, corrected: corrected).map { "\($0.spoken) -> \($0.written)" }
    }

    func testMergesNeighbouringChangedWordsIntoOnePhrase() {
        XCTAssertEqual(
            suggestions("Ich schreibe die Tat gleich fertig.", "Ich schreibe das Diktat gleich fertig."),
            ["die tat -> das Diktat"]
        )
    }

    func testSingleWordMishearingIsSuggested() {
        XCTAssertEqual(suggestions("Starte Postgress bitte.", "Starte Postgres bitte."), ["postgress -> Postgres"])
        XCTAssertEqual(suggestions("Das ist im Git Hub Ticket.", "Das ist im GitHub Ticket."), ["git hub -> GitHub"])
    }

    func testNeverSuggestsRulesForFunctionWords() {
        XCTAssertEqual(suggestions("Ich sehe die Haus.", "Ich sehe das Haus."), [])
        XCTAssertEqual(suggestions("Er kommt und geht.", "Er kommt oder geht."), [])
    }

    func testIgnoresPunctuationCaseInsertionsAndDeletions() {
        XCTAssertEqual(suggestions("das ist gut", "Das ist gut."), [])
        XCTAssertEqual(suggestions("Das ist gut.", "Das ist wirklich gut."), [])
        XCTAssertEqual(suggestions("Das ist ja gut.", "Das ist gut."), [])
    }

    func testSkipsLongRewrites() {
        XCTAssertEqual(
            suggestions("Wir machen das morgen früh ganz sicher fertig.", "Erledigt bis Freitag, versprochen."),
            []
        )
    }

    func testFindsSeveralSeparateCorrections() {
        XCTAssertEqual(
            suggestions("Type script und Kuber netes laufen.", "TypeScript und Kubernetes laufen."),
            ["type script -> TypeScript", "kuber netes -> Kubernetes"]
        )
    }

    func testDropsSuggestionsTheDictionaryAlreadyHas() {
        let existing = [DictionaryEntry(spoken: "postgress", written: "Postgres")]
        let result = CorrectionSuggester.suggestions(original: "Starte Postgress.", corrected: "Starte Postgres.", existing: existing)
        XCTAssertEqual(result, [])
    }
}
