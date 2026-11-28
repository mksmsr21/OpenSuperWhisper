# Changes in this fork

Changes compared to [Starmel/OpenSuperWhisper](https://github.com/Starmel/OpenSuperWhisper) at commit `c8e6fe7`.

## 2026-11-28

- Pause Spotify and Music while recording and resume afterwards (only if they were playing).
- Live level bars in the recording indicator.
- Recording indicator centered at the bottom of the screen, above the Dock.
- Optional clean-up of dictations on device or with Claude Haiku, with fallback to the raw text.
- Clean-up style chosen by the app that receives the text.
- Dictionary with spelling hints for Whisper and replacements after recognition.
- Dictionary suggestions from corrections in the history and from words Whisper is unsure about, always with confirmation.
- Modifier triggers start after a short hold, so key combinations no longer start a recording.
- Hint when macOS still uses the 🌐 Fn key.
- New black and white app icon and template menu bar icon.
- Signed local release build script and a separate Debug bundle id.
- Test host releases Whisper Metal resources before exiting.
