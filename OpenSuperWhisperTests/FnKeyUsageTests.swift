import XCTest
@testable import OpenSuperWhisper

final class FnKeyUsageTests: XCTestCase {
    func testOnlyDoNothingLeavesFnToTheApp() {
        XCTAssertFalse(FnKeySystemUsage.interferes(usageType: 0))
        XCTAssertTrue(FnKeySystemUsage.interferes(usageType: 1), "change input source")
        XCTAssertTrue(FnKeySystemUsage.interferes(usageType: 2), "show emoji")
        XCTAssertTrue(FnKeySystemUsage.interferes(usageType: 3), "start dictation")
        XCTAssertTrue(FnKeySystemUsage.interferes(usageType: nil), "unset means the macOS default, which uses the key")
    }
}

