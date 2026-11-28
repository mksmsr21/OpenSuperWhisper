# OpenSuperWhisper

> This is a fork of [Starmel/OpenSuperWhisper](https://github.com/Starmel/OpenSuperWhisper) by Starmel and contributors, under the same MIT License. Everything from "About the original app" on describes the original app, and all credit for it goes to its authors.

## What's new in this fork

<p align="center"><img src="docs/fork-icon.png" width="128" alt="App icon of this fork" /></p>

- **Pause music while recording.** Spotify and Music pause when a recording starts, but only if they were playing, and resume when it ends. Works with Spotify Connect speakers too. Off by default.
- **Live level bars.** The recording indicator shows eleven bars that follow the microphone level instead of a "Recording..." label.
- **Indicator at the bottom center.** The indicator sits centered just above the Dock on the screen you are working on.
- **Clean up dictations.** Removes filler words, applies self-corrections ("Tuesday, no, Wednesday" becomes "Wednesday") and adds punctuation, either on device with Apple's language model or with Claude Haiku. If the model fails, takes longer than 2 seconds or returns something that does not look like a cleaned version of your words, the raw text is pasted instead.
- **Clean-up style per app.** The app that receives the text decides the style: light for terminals and code editors (commands and file names stay untouched), formal for mail, casual for chat, standard elsewhere. Editable in Settings.
- **Dictionary.** Your own terms are passed to Whisper as spelling hints and replaced after recognition, as whole words and in any case (for example "git hub" becomes "GitHub").
- **Learning with confirmation.** Correct a transcription in the history and the app offers the changed phrase as a dictionary entry. Words Whisper repeatedly recognizes with low confidence show up under "Often unsure" in Settings. Nothing is learned without your confirmation.
- **Hold delay for modifier triggers.** A single modifier trigger such as Fn starts recording only after being held alone for 200 ms (adjustable), so shortcuts like Fn + F12 no longer start a recording. A quick tap still toggles recording.
- **Globe key hint.** If macOS still uses the 🌐 Fn key itself, Settings show how to set "Press 🌐 key to" to "Do Nothing".
- **New icon.** A black and white app icon and a template menu bar icon.

## Building this fork locally

Follow "Building locally" below, then build a signed release so that macOS keeps microphone, accessibility and input monitoring permissions across rebuilds:

1. In Keychain Access, choose Certificate Assistant > Create a Certificate. Name it `OpenSuperWhisper Local`, identity type "Self Signed Root", certificate type "Code Signing".
2. Run `./run.sh build` once to prepare whisper.cpp, autocorrect and libomp.
3. Run `Scripts/build_local_release.sh`. Set `SIGN_IDENTITY` to use another certificate, for example "Apple Development".
4. Copy `build/Build/Products/Release/OpenSuperWhisper.app` to `/Applications`.

The Debug build uses its own bundle id (`ru.starmel.OpenSuperWhisper.debug`), so test runs never touch the settings or permissions of the installed app. Icons are generated with `swift Scripts/make_icons.swift <output-dir>`.

## Privacy

- Recording, transcription, the dictionary, the learned words and on-device clean-up stay on your Mac.
- Only when you choose Claude Haiku for clean-up, the transcribed text of each dictation is sent to the Anthropic API. The API key is stored in your macOS keychain, never in files or logs.
- The app never reads text from other apps. Pausing music only asks Spotify or Music whether they are playing.

## About the original app

OpenSuperWhisper is a macOS application that provides real-time audio transcription using the Whisper model. It offers a seamless way to record and transcribe audio with customizable settings and keyboard shortcuts.

<p align="center">
<img src="docs/image.png" width="400" /> <img src="docs/image_indicator.png" width="400" />
</p>

## Features

- 🎙️ Real-time audio recording and transcription
- 🧠 Two transcription engines: [Whisper](https://github.com/ggerganov/whisper.cpp) and [Parakeet](https://github.com/AntinomyCollective/FluidAudio) — download models directly from the app
- ⌨️ Global keyboard shortcuts — key combination or single modifier key (e.g. Left ⌘, Right ⌥, Fn)
- 🖱️ Mouse button trigger — bind the middle or an extra (thumb) mouse button to start/stop recording
- ✊ Hold-to-record mode — hold the shortcut, modifier key or mouse button to record, release to stop
- 📁 Drag & drop audio files for transcription with queue processing
- 🎤 Microphone selection — switch between built-in, external, Bluetooth and iPhone (Apple Continuity) mics from the menu bar
- 🌍 Support for multiple languages with auto-detection
- 🇯🇵🇨🇳🇰🇷 Asian language autocorrect ([autocorrect](https://github.com/huacnlee/autocorrect))

## Installation

```shell
brew update # Optional
brew install opensuperwhisper
```

Or from [GitHub releases page](https://github.com/Starmel/OpenSuperWhisper/releases).

## Requirements

- macOS (Apple Silicon/ARM64)

## Support

If you encounter any issues or have questions, please:
1. Check the existing issues in the repository
2. Create a new issue with detailed information about your problem
3. Include system information and logs when reporting bugs

## Building locally

To build locally, you'll need:

    git clone git@github.com:Starmel/OpenSuperWhisper.git
    cd OpenSuperWhisper
    git submodule update --init --recursive
    brew install cmake libomp rust ruby
    gem install xcpretty
    ./run.sh build

In case of problems, consult `.github/workflows/build.yml` which is our CI workflow
where the app gets built automatically on GitHub's CI.

## Contributing

Contributions are welcome! Please feel free to submit pull requests or create issues for bugs and feature requests.

### Contribution TODO list

- [ ] Streaming transcription
- [ ] Custom dictionary / keyword boosting ([#19](https://github.com/Starmel/OpenSuperWhisper/issues/19))
- [ ] Intel macOS compatibility ([#15](https://github.com/Starmel/OpenSuperWhisper/issues/15))
- [ ] Agent mode ([#14](https://github.com/Starmel/OpenSuperWhisper/issues/14))
- [x] Background app ([#8](https://github.com/Starmel/OpenSuperWhisper/issues/8))
- [x] Support long-press single key audio recording ([#18](https://github.com/Starmel/OpenSuperWhisper/issues/18))

## License

OpenSuperWhisper is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.

## Whisper Models

You can download Whisper model files (`.bin`) from the [Whisper.cpp Hugging Face repository](https://huggingface.co/ggerganov/whisper.cpp/tree/main). Place the downloaded `.bin` files in the app's models directory. On first launch, the app will attempt to copy a default model automatically, but you can add more models manually.

### Hebrew (ivrit.ai)

For Hebrew transcription, download the **"Turbo V3 Hebrew"** model from Settings → Model. It is [ivrit.ai](https://www.ivrit.ai/)'s Hebrew fine-tune of `whisper-large-v3-turbo` ([whisper-large-v3-turbo-ggml](https://huggingface.co/ivrit-ai/whisper-large-v3-turbo-ggml)) — the same base model as the other "Turbo V3" entries, but tuned for Hebrew. Selecting it automatically sets the input language to Hebrew, which these models require to be set explicitly.
