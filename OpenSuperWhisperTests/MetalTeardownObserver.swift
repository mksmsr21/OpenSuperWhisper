import XCTest
@testable import OpenSuperWhisper

/// ggml-metal aborts in its static destructors when a Whisper context still holds
/// Metal resources at process exit. The app releases them in applicationShouldTerminate;
/// the test host exits without that, so the same shutdown runs when the bundle finishes.
@objc(MetalTeardownObserver)
final class MetalTeardownObserver: NSObject, XCTestObservation {
    override init() {
        super.init()
        XCTestObservationCenter.shared.addTestObserver(self)
    }

    func testBundleDidFinish(_ testBundle: Bundle) {
        var finished = false
        Task { @MainActor in
            await TranscriptionService.shared.shutdown()
            finished = true
        }
        while !finished {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }
}
