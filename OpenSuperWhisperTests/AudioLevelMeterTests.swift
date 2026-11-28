import XCTest
@testable import OpenSuperWhisper

final class AudioLevelMeterTests: XCTestCase {
    func testStartsSilentWithFixedBarCount() {
        let meter = AudioLevelMeter(barCount: 11)
        XCTAssertEqual(meter.levels, Array(repeating: 0, count: 11))
    }

    func testNormalizationIsClampedAndMonotonic() {
        XCTAssertEqual(AudioLevelMeter.normalizedLevel(rms: 0), 0)
        XCTAssertEqual(AudioLevelMeter.normalizedLevel(rms: 1), 1)
        XCTAssertEqual(AudioLevelMeter.normalizedLevel(rms: 0.0001), 0, "room noise stays flat")
        let quiet = AudioLevelMeter.normalizedLevel(rms: 0.01)
        let normal = AudioLevelMeter.normalizedLevel(rms: 0.05)
        XCTAssertGreaterThan(quiet, 0)
        XCTAssertGreaterThan(normal, quiet)
        XCTAssertLessThan(normal, 1)
    }

    func testNewestLevelEntersOnTheRightAndHistoryShiftsLeft() {
        var meter = AudioLevelMeter(barCount: 3)
        meter.push(rms: 1)
        XCTAssertEqual(meter.levels[0], 0)
        XCTAssertEqual(meter.levels[1], 0)
        XCTAssertGreaterThan(meter.levels[2], 0)

        let first = meter.levels[2]
        meter.push(rms: 1)
        XCTAssertEqual(meter.levels[1], first)
        XCTAssertGreaterThan(meter.levels[2], first, "keeps rising towards the loud level")
    }

    func testFallsSlowerThanItRises() {
        var meter = AudioLevelMeter(barCount: 1)
        meter.push(rms: 1)
        let riseStep = meter.levels[0]

        for _ in 0..<20 { meter.push(rms: 1) }
        let peak = meter.levels[0]
        meter.push(rms: 0)
        let fallStep = peak - meter.levels[0]

        XCTAssertGreaterThan(meter.levels[0], 0, "does not drop to zero at once")
        XCTAssertLessThan(fallStep, riseStep)
    }

    func testResetReturnsToSilence() {
        var meter = AudioLevelMeter(barCount: 4)
        meter.push(rms: 1)
        meter.reset()
        XCTAssertEqual(meter.levels, Array(repeating: 0, count: 4))
    }
}
