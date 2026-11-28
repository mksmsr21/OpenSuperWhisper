import Foundation

/// Debounces a modifier-only trigger so that shortcuts such as Fn + F12 never
/// start a recording: the trigger has to be held alone for `delay` first.
/// A quick tap still toggles, and a key pressed while the trigger is held
/// after the start discards that recording.
final class TriggerHoldGate {
    enum Action: Equatable {
        /// Behaves like the trigger going down (start, or stop a running toggle recording).
        /// `held` is true when the trigger has already been held for the delay.
        case start(held: Bool)
        /// Behaves like the trigger going up (ends a hold-to-record recording).
        case release
        /// Discards the recording that this press started.
        case cancel
    }

    private enum State {
        case idle
        case waiting(cancelTimer: () -> Void)
        case started
        case passthrough
        case blocked
    }

    private let delay: TimeInterval
    private let schedule: (TimeInterval, @escaping () -> Void) -> () -> Void
    private let isRecordingActive: () -> Bool
    private let perform: (Action) -> Void
    private var state: State = .idle

    init(
        delay: TimeInterval,
        schedule: @escaping (TimeInterval, @escaping () -> Void) -> () -> Void,
        isRecordingActive: @escaping () -> Bool,
        perform: @escaping (Action) -> Void
    ) {
        self.delay = delay
        self.schedule = schedule
        self.isRecordingActive = isRecordingActive
        self.perform = perform
    }

    func triggerDown() {
        if isRecordingActive() || delay <= 0 {
            state = .passthrough
            perform(.start(held: false))
            return
        }
        var fired = false
        let cancel = schedule(delay) { [weak self] in
            guard let self, case .waiting = self.state, !fired else { return }
            fired = true
            self.state = .started
            self.perform(.start(held: true))
        }
        state = .waiting(cancelTimer: cancel)
    }

    func triggerUp() {
        switch state {
        case .waiting(let cancelTimer):
            cancelTimer()
            perform(.start(held: false))
            perform(.release)
        case .started, .passthrough:
            perform(.release)
        case .idle, .blocked:
            break
        }
        state = .idle
    }

    func otherInput() {
        switch state {
        case .waiting(let cancelTimer):
            cancelTimer()
            state = .blocked
        case .started:
            perform(.cancel)
            state = .blocked
        case .idle, .passthrough, .blocked:
            break
        }
    }
}
