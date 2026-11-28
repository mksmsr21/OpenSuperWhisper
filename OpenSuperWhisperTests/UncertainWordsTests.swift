import XCTest
@testable import OpenSuperWhisper

final class UncertainWordsTests: XCTestCase {
    func testJoinsTokensIntoWordsAndKeepsTheLowestProbability() {
        let tokens: [UncertainWords.Token] = [
            .init(text: " Öffne", probability: 0.95),
            .init(text: " Post", probability: 0.9),
            .init(text: "gress", probability: 0.3),
            .init(text: " bitte", probability: 0.4),
            .init(text: ".", probability: 0.2),
        ]
        XCTAssertEqual(UncertainWords.uncertain(in: tokens), ["postgress", "bitte"])
    }

    func testIgnoresShortWordsNumbersAndPunctuation() {
        let tokens: [UncertainWords.Token] = [
            .init(text: " an", probability: 0.1),
            .init(text: " 42", probability: 0.1),
            .init(text: " ...", probability: 0.1),
            .init(text: " Kubernetes", probability: 0.49),
        ]
        XCTAssertEqual(UncertainWords.uncertain(in: tokens), ["kubernetes"])
    }

    func testCandidatesNeedRepeatsAndSkipKnownOrIgnoredWords() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "UncertainWordsTests"))
        defaults.removePersistentDomain(forName: "UncertainWordsTests")
        let tracker = UncertainWordTracker(defaults: defaults)

        tracker.record(["postgress", "github", "kubectl"])
        XCTAssertEqual(tracker.candidates(known: []), [], "one occurrence is not enough")

        tracker.record(["postgress", "github", "kubectl"])
        tracker.record(["kubectl"])
        let known = [DictionaryEntry(spoken: "git hub", written: "GitHub")]
        tracker.ignore("postgress")

        XCTAssertEqual(tracker.candidates(known: known).map(\.word), ["kubectl"])
        XCTAssertEqual(tracker.candidates(known: known).first?.count, 3)

        tracker.record(["postgress"])
        XCTAssertEqual(tracker.candidates(known: known).map(\.word), ["kubectl"], "ignored stays ignored")
    }
}
