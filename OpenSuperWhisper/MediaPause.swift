import AppKit

protocol MediaPlayerControlling: AnyObject {
    /// Pauses playback if the player is currently playing and reports whether it did.
    func pauseIfPlaying() -> Bool
    func resume()
}

/// Pauses media players that are playing when a recording begins and resumes
/// exactly those players once the recording session has ended.
final class MediaPauseCoordinator {
    static let shared = MediaPauseCoordinator(
        players: [
            ScriptableMediaPlayer(bundleIdentifier: "com.spotify.client"),
            ScriptableMediaPlayer(bundleIdentifier: "com.apple.Music"),
        ],
        isEnabled: { AppPreferences.shared.pauseMediaWhileRecording },
        perform: { work in serialQueue.async(execute: work) }
    )

    // Apple Events to players can take a moment (e.g. Spotify Connect),
    // so they run off the main thread but strictly in order.
    private static let serialQueue = DispatchQueue(label: "OpenSuperWhisper.MediaPause")

    private let players: [MediaPlayerControlling]
    private let isEnabled: () -> Bool
    private let perform: (@escaping () -> Void) -> Void
    private var pausedPlayers: [MediaPlayerControlling] = []

    init(
        players: [MediaPlayerControlling],
        isEnabled: @escaping () -> Bool,
        perform: @escaping (@escaping () -> Void) -> Void
    ) {
        self.players = players
        self.isEnabled = isEnabled
        self.perform = perform
    }

    func recordingDidBegin() {
        guard isEnabled() else { return }
        perform { [self] in
            pausedPlayers = players.filter { $0.pauseIfPlaying() }
        }
    }

    func recordingDidEnd() {
        perform { [self] in
            let toResume = pausedPlayers
            pausedPlayers = []
            toResume.forEach { $0.resume() }
        }
    }
}

/// Controls a player that understands the standard `player state`, `pause`
/// and `play` AppleScript commands (Spotify, Music). Never launches the app.
final class ScriptableMediaPlayer: MediaPlayerControlling {
    private let bundleIdentifier: String

    init(bundleIdentifier: String) {
        self.bundleIdentifier = bundleIdentifier
    }

    func pauseIfPlaying() -> Bool {
        guard isRunning else { return false }
        let result = run("""
            tell application id "\(bundleIdentifier)"
                if player state is playing then
                    pause
                    return true
                end if
            end tell
            return false
            """)
        return result?.booleanValue ?? false
    }

    func resume() {
        guard isRunning else { return }
        // Plain `play`: right after `pause` the reported state can still lag
        // behind (notably with Spotify Connect), so it is not checked here.
        _ = run("tell application id \"\(bundleIdentifier)\" to play")
    }

    private var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    private func run(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            print("Media control for \(bundleIdentifier) failed: \(error)")
        }
        return result
    }
}
