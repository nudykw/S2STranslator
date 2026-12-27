# native — S2STranslator (Swift)

Native stage (Swift 6, macOS 15.0+, Apple Silicon). Capture P02_02 (Core
Audio Taps + ScreenCaptureKit), STT P02_03 (WhisperKit), translation
P02_04 (Apple Translation), TTS P02_05 (AVSpeech + Piper, P03_05), UI
P02_06, acceptance P02_07.

## Build and tests

```bash
cd native
swift build            # .build/debug/s2st
swift test             # 30 tests
./scripts/fetch_onnxruntime.sh   # once: ONNX Runtime 1.32 bundle (MIT, gitignored)
```

## Structure

```
Sources/S2STCore/
  Protocols.swift            AudioCapture / STT, CaptureError, Transcript
  Config.swift               YAML 1:1 with mvp/config.example.yaml (Yams)
  Paths.swift                ~/Library/Application Support/S2STranslator/{config.yaml,Models,Voices}
  Permissions/SystemPermissions.swift   Screen Recording + Settings deep-links
  Capture/
    AppAudioSource.swift     list of running apps with audio (Core Audio process objects)
    CoreAudioTapsCapture.swift    primary capture: per-app or all system audio (macOS 14.2+)
    ScreenCaptureAudioCapture.swift  fallback: all system audio via ScreenCaptureKit
    CoreAudioDevices.swift   output devices (BlackHole check, output selection)
    MonoResampler.swift      downmix → mono 16 kHz (AVAudioConverter)
    SampleQueue.swift        blocking sample queue (audio thread → pipeline)
    WAVFile.swift            16-bit PCM mono WAV (smoke tests)
  STT/
    WhisperKitSTT.swift      WhisperKit (CoreML), models tiny/base/small/large-v3/turbo
    LanguageTracker.swift    detection stability: phrases ≥1.5 s, 2 in a row
  VAD/
    SileroVAD.swift           streaming Silero VAD via FluidAudio (CoreML), chunk_seconds cap
  Pipeline/
    Mixer.swift               mixer formula 1:1 with the MVP
    AudioOutput.swift         output via AVAudioEngine (optional explicit device)
    Pipeline.swift            capture → VAD → STT → MT → TTS → mixer → output
                             (latest-only PhraseMailbox: no backlog tail)
  TTS/
    SpeechSynthesizerTTS.swift  AVSpeech → PCM buffers → mono 16 kHz, auto-speed, voice choice
    PiperTTS.swift            Piper VITS (espeak-ng + ONNX Runtime), auto-speed (accelerate only)
    Phonemizer.swift          espeak-ng phonemization (port of phonemize_espeak.py)
  Translation/
    AppleTranslator.swift    Apple Translation (installedSource:, macOS 26+), 800-char chunking
    TranslationHost.swift    SwiftUI .translationTask host (pack downloads, P02_06)
Sources/CPiper/                C bridge: espeak-ng phonemization + ONNX Runtime VITS inference
Sources/s2st-cli/main.swift  probe: list-apps / check-config / capture / stt / play /
                             permissions / languages / translate / voices / say / vad / run
App/                          SwiftUI app (xcodegen): MenuBarExtra, Settings, onboarding, hotkey
  project.yml                 xcodegen project (bundle id local.s2st.translator, LSUIElement)
  Sources/{S2STApp,AppState,MenuBarView,SettingsView,OnboardingView,HotkeyManager}.swift
  Resources/Localizable.xcstrings   9 locales (en, uk, ru, de, fr, es, pt, zh-Hans, ja)
scripts/
  build_app.sh                xcodegen → xcodebuild → codesign → /Applications → launch
  localize.py                 draft auto-translation of strings (dev-time, Google Translate)
  fetch_onnxruntime.sh        fetch the ONNX Runtime 1.32 osx-arm64 bundle into Vendor/
```

## CLI probe

```bash
BIN=native/.build/debug/s2st
$BIN permissions                      # permission status + Taps availability
$BIN list-apps                        # running apps with audio (something must be playing)
$BIN check-config mvp/config.example.yaml
$BIN capture --seconds 10 --out cap.wav [--app <bundleID>] [--source taps|sckit]
$BIN stt --file cap.wav [--model small] [--language auto]
$BIN play --file mvp/smoke_capture.wav --device "MacBook Pro Speakers"   # smoke player
$BIN languages                       # Apple Translation languages and pair statuses
$BIN translate --text "Hello" --source en --target ru
$BIN voices [--language ru]
$BIN say --text "Hello!" --language en [--out say.wav] [--target-duration 1.2]
$BIN say --engine piper --text "..." --language ru [--out say.wav]
```

## App

```bash
# one command: xcodegen → xcodebuild → codesign → /Applications → launch
native/scripts/build_app.sh
```

The build is signed with the self-signed certificate `S2ST Self-Signed`
(keychain `~/Library/Keychains/s2st-signing.keychain-db`). Why: TCC
("Screen Recording & System Audio") keys ad-hoc apps by cdhash, and every
rebuild reset the permission. With a certificate the designated
requirement is stable (`identifier + certificate leaf`) and the
permission persists across rebuilds. The one-time certificate setup is
described in the header of `scripts/build_app.sh`.

`output_device: default` in the config → the app follows the system
output and moves itself when it changes
(`AVAudioEngineConfigurationChange`); an explicit device name pins the
output.

## Traps

- **Permissions.** Core Audio Taps and ScreenCaptureKit are covered by
  the single "Screen Recording & System Audio" grant. Without it, capture
  gives a clear error (`CaptureError.permissionDenied`). macOS grants the
  permission to the *host* app (the terminal in CLI smoke tests).
- **Default output may be a dead aggregate** (AirPods off →
  `S2STrabslator Multi-Output` does not play, `afplay` fails with -10875).
  That is why the probe has `play --device ...`: it plays to an explicit
  device via `kAudioOutputUnitProperty_CurrentDevice` without changing
  system settings.
- **FluidAudio does not fit**: v0.9.1 is Parakeet/TDT only (English).
  Verified by reading the sources; decision D12 — WhisperKit (CoreML).
- **Core Audio Taps:** `CATapDescription.isExclusive` depends on the
  target: a global tap requires **true**, per-app requires **false** —
  otherwise silence (verified).
- **sherpa-onnx SwiftPM is broken** (onnxruntime-libs zip does not unpack,
  broken symlink; 146 MB × platforms) → VAD is done on FluidAudio Silero
  VAD (CoreML, D14).
- **ScreenCaptureKit:** `CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer`
  must be called with `bufferListSizeNeededOut` (otherwise -12737
  ArrayTooSmall); a blocking `semaphore.wait()` inside an async context
  hangs SCKit — `AudioCapture.start/stop` are async.
- **Translation framework:** platform is macOS 15.0; `TranslationSession(installedSource:target:)`
  is available from macOS 26.0 and works only for installed pairs
  (CLI/tests). Pack downloads happen only via SwiftUI `.translationTask`
  + `prepareTranslation()` (no headless API). `TranslationSession` is not
  Sendable — a session is created per call (warm ~0.07–0.18 s); do not
  store it in an actor.
- **AVSpeech:** `writeUtterance` does not deliver a final empty buffer —
  finish on a gap in the data (buffers arrive every ≤7 ms, idle 0.15 s);
  callbacks arrive on the main run loop (the CLI pumps `RunLoop.main.run`,
  the SwiftUI app does it itself); reuse the synthesizer (first `write`
  ≈ 1 s, warm ≈ 0.1 s); in a compiled binary only compact voices are
  visible (ru Milena, uk Lesya).
- **espeak-ng is not thread-safe** (global voice/tables): wrap every call
  in a pthread mutex, otherwise parallel tests crash with SIGSEGV. In
  1.52 there is no `espeak_TextToPhonemesWithTerminator` — detect the
  terminator from the consumed text fragment.
- **Yams**: `Yams.dump` writes `Double` as `1e+0`, and `Yams.load` reads
  that as a string → round-trip broke. Use `YAMLDecoder`/`YAMLEncoder`.
