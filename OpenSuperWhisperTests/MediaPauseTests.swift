import XCTest
@testable import OpenSuperWhisper

private final class FakePlayer: MediaPlayerControlling {
    var isPlaying: Bool
    private(set) var pauses = 0
    private(set) var resumes = 0

    init(isPlaying: Bool) { self.isPlaying = isPlaying }

    func pauseIfPlaying() -> Bool {
        guard isPlaying else { return false }
        isPlaying = false
        pauses += 1
        return true
    }

    func resume() {
        isPlaying = true
        resumes += 1
    }
}

private func makeCoordinator(_ players: [MediaPlayerControlling], enabled: Bool = true) -> MediaPauseCoordinator {
    MediaPauseCoordinator(players: players, isEnabled: { enabled }, perform: { $0() })
}

final class MediaPauseCoordinatorTests: XCTestCase {
    func testPausesPlayingPlayerAndResumesItAfterRecording() {
        let spotify = FakePlayer(isPlaying: true)
        let coordinator = makeCoordinator([spotify])

        coordinator.recordingDidBegin()
        XCTAssertFalse(spotify.isPlaying)

        coordinator.recordingDidEnd()
        XCTAssertTrue(spotify.isPlaying)
        XCTAssertEqual(spotify.resumes, 1)
    }

    func testLeavesStoppedPlayerStoppedAfterRecording() {
        let spotify = FakePlayer(isPlaying: false)
        let coordinator = makeCoordinator([spotify])

        coordinator.recordingDidBegin()
        coordinator.recordingDidEnd()

        XCTAssertFalse(spotify.isPlaying)
        XCTAssertEqual(spotify.resumes, 0)
    }

    func testResumesOnlyThePlayersItPaused() {
        let spotify = FakePlayer(isPlaying: true)
        let music = FakePlayer(isPlaying: false)
        let coordinator = makeCoordinator([spotify, music])

        coordinator.recordingDidBegin()
        coordinator.recordingDidEnd()

        XCTAssertEqual(spotify.resumes, 1)
        XCTAssertEqual(music.resumes, 0)
    }

    func testDoesNothingWhenDisabled() {
        let spotify = FakePlayer(isPlaying: true)
        let coordinator = makeCoordinator([spotify], enabled: false)

        coordinator.recordingDidBegin()
        coordinator.recordingDidEnd()

        XCTAssertEqual(spotify.pauses, 0)
        XCTAssertEqual(spotify.resumes, 0)
    }

    func testResumesOnceWhenEndIsReportedTwice() {
        let spotify = FakePlayer(isPlaying: true)
        let coordinator = makeCoordinator([spotify])

        coordinator.recordingDidBegin()
        coordinator.recordingDidEnd()
        coordinator.recordingDidEnd()

        XCTAssertEqual(spotify.resumes, 1)
    }
}

@MainActor
final class RecordingSessionMediaPauseTests: XCTestCase {
    func testSessionPausesOnBeginAndResumesOnFinish() throws {
        let spotify = FakePlayer(isPlaying: true)
        let session = RecordingSessionController(mediaPause: makeCoordinator([spotify]))

        let id = try XCTUnwrap(session.begin {})
        XCTAssertFalse(spotify.isPlaying)

        session.requestStop()
        XCTAssertFalse(spotify.isPlaying, "playback stays paused while the recording is transcribed")

        session.finish(id)
        XCTAssertTrue(spotify.isPlaying)
    }

    func testRejectedBeginDoesNotPauseAgain() throws {
        let spotify = FakePlayer(isPlaying: true)
        let session = RecordingSessionController(mediaPause: makeCoordinator([spotify]))

        _ = try XCTUnwrap(session.begin {})
        XCTAssertNil(session.begin {})

        XCTAssertEqual(spotify.pauses, 1)
    }

    func testStaleFinishDoesNotResumeDuringNewRecording() throws {
        let spotify = FakePlayer(isPlaying: true)
        let session = RecordingSessionController(mediaPause: makeCoordinator([spotify]))

        let old = try XCTUnwrap(session.begin {})
        session.finish(old)
        XCTAssertTrue(spotify.isPlaying)

        _ = try XCTUnwrap(session.begin {})
        session.finish(old)

        XCTAssertFalse(spotify.isPlaying)
    }
}
