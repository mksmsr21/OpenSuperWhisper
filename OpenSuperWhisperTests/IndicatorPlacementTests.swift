import XCTest
@testable import OpenSuperWhisper

final class IndicatorPlacementTests: XCTestCase {
    private let window = CGSize(width: 256, height: 96)
    private let card = CGSize(width: 200, height: 36)

    func testCardSitsCenteredJustAboveTheDock() {
        // 1512x982 screen, Dock at the bottom takes 70 pt, menu bar 33 pt.
        let visible = CGRect(x: 0, y: 70, width: 1512, height: 879)
        let origin = IndicatorPlacement.windowOrigin(windowSize: window, cardSize: card, visibleFrame: visible)

        let cardMidX = origin.x + window.width / 2
        let cardBottom = origin.y + (window.height - card.height) / 2
        XCTAssertEqual(cardMidX, visible.midX)
        XCTAssertEqual(cardBottom, visible.minY + IndicatorPlacement.bottomMargin)
    }

    func testUsesTheGivenScreenEvenWhenItIsNotTheFirst() {
        // Second display to the right with a hidden Dock.
        let visible = CGRect(x: 1512, y: -200, width: 2560, height: 1415)
        let origin = IndicatorPlacement.windowOrigin(windowSize: window, cardSize: card, visibleFrame: visible)

        XCTAssertEqual(origin.x + window.width / 2, visible.midX)
        XCTAssertEqual(origin.y + (window.height - card.height) / 2, visible.minY + IndicatorPlacement.bottomMargin)
    }
}
