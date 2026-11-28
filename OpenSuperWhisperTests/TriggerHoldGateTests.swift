import XCTest
@testable import OpenSuperWhisper

private final class ManualScheduler {
    private(set) var pending: [(id: Int, work: () -> Void)] = []
    private var nextID = 0

    func schedule(_ delay: TimeInterval, _ work: @escaping () -> Void) -> () -> Void {
        nextID += 1
        let id = nextID
        pending.append((id, work))
        return { [weak self] in self?.pending.removeAll { $0.id == id } }
    }

    func fire() {
        let due = pending
        pending.removeAll()
        due.forEach { $0.work() }
    }
}

final class TriggerHoldGateTests: XCTestCase {
    private var scheduler: ManualScheduler!
    private var actions: [TriggerHoldGate.Action] = []
    private var recording = false

    private func makeGate(delay: TimeInterval = 0.2) -> TriggerHoldGate {
        scheduler = ManualScheduler()
        actions = []
        return TriggerHoldGate(
            delay: delay,
            schedule: { [unowned self] delay, work in self.scheduler.schedule(delay, work) },
            isRecordingActive: { [unowned self] in self.recording },
            perform: { [unowned self] action in self.actions.append(action) }
        )
    }

    func testStartsOnlyAfterHoldingTheTriggerAlone() {
        let gate = makeGate()
        gate.triggerDown()
        XCTAssertEqual(actions, [], "nothing starts before the delay, so music keeps playing")

        scheduler.fire()
        XCTAssertEqual(actions, [.start(held: true)])

        gate.triggerUp()
        XCTAssertEqual(actions, [.start(held: true), .release])
    }

    func testAnotherKeyDuringTheDelayStartsNothing() {
        let gate = makeGate()
        gate.triggerDown()
        gate.otherInput()
        scheduler.fire()
        gate.triggerUp()

        XCTAssertEqual(actions, [])
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    func testAnotherKeyAfterTheStartDiscardsTheRecording() {
        let gate = makeGate()
        gate.triggerDown()
        scheduler.fire()
        gate.otherInput()
        gate.otherInput()
        gate.triggerUp()

        XCTAssertEqual(actions, [.start(held: true), .cancel])
    }

    func testQuickTapAloneStillTogglesRecording() {
        let gate = makeGate()
        gate.triggerDown()
        gate.triggerUp()

        XCTAssertEqual(actions, [.start(held: false), .release])
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    func testPressWhileRecordingStopsImmediately() {
        let gate = makeGate()
        recording = true
        gate.triggerDown()
        XCTAssertEqual(actions, [.start(held: false)], "a running toggle recording stops without waiting")

        gate.otherInput()
        gate.triggerUp()
        XCTAssertEqual(actions, [.start(held: false), .release])
    }

    func testTypingAfterReleaseDoesNotCancel() {
        let gate = makeGate()
        gate.triggerDown()
        gate.triggerUp()
        gate.otherInput()

        XCTAssertEqual(actions, [.start(held: false), .release])
    }

    func testZeroDelayStartsAtOnce() {
        let gate = makeGate(delay: 0)
        gate.triggerDown()

        XCTAssertEqual(actions, [.start(held: false)])
        XCTAssertTrue(scheduler.pending.isEmpty)
    }
}
