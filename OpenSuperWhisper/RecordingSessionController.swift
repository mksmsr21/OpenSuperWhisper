import Foundation

@MainActor
final class RecordingSessionController {
    static let shared = RecordingSessionController(mediaPause: .shared)
    private(set) var currentID: UUID?
    private(set) var isCapturing = false
    private var stopAction: (() -> Void)?
    private let mediaPause: MediaPauseCoordinator?
    var hasSession: Bool { currentID != nil }

    init(mediaPause: MediaPauseCoordinator? = nil) {
        self.mediaPause = mediaPause
    }

    func begin(stop: @escaping () -> Void) -> UUID? {
        guard currentID == nil else { return nil }
        let id = UUID()
        currentID = id
        isCapturing = true
        stopAction = stop
        mediaPause?.recordingDidBegin()
        return id
    }

    func requestStop() {
        guard isCapturing else { return }
        isCapturing = false
        let action = stopAction
        stopAction = nil
        action?()
    }

    func finish(_ id: UUID?) {
        guard let id, currentID == id else { return }
        currentID = nil
        isCapturing = false
        stopAction = nil
        mediaPause?.recordingDidEnd()
    }
}
