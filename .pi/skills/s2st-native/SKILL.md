---
name: s2st-native
description: "Plan and build the native S2STranslator app (Swift preferred, Rust alternative) after the Python MVP: FluidAudio/WhisperKit STT, Apple Translation framework, Piper via ONNX Runtime or AVSpeechSynthesizer, ScreenCaptureKit/Core Audio Taps capture, menu-bar UI with mixer. Use when starting Phase 2 in ~/Projects/MacOS/S2STranslator, migrating config/interfaces from mvp/, or deciding Swift vs Rust. Always read AGENTS.md, plans/status_current.md and plans/P02_phase_native.md first."
---

# S2STranslator — native stage

## When to start

Only after Phase 1 (MVP) with measured latency. Do not build the native
UI before the pipeline has proven it works.

## Language decision: Swift preferred (D8)

- **Swift:** Apple Translation framework (ru/uk, offline) — Swift-only;
  AVSpeechSynthesizer — Apple-only; ScreenCaptureKit/Core Audio Taps —
  native. UI — SwiftUI menu-bar app.
- **Rust:** only if a ru/uk translation/voice engine appears that does
  not require Swift. There is none now — Rust only if Swift becomes
  unsuitable, and then MT/TTS via ONNX Runtime / CTranslate2 by hand.

## Components (docs/engines.md)

| Stage | Native choice | Forbidden |
|---|---|---|
| Capture | ScreenCaptureKit `capturesAudio`; per-app — Core Audio Taps | — |
| STT | FluidAudio (Whisper) or WhisperKit (CoreML) | Parakeet/Moonshine (English only) |
| Translation | Apple Translation framework | — |
| TTS | Piper via ONNX Runtime (ru/uk voices) or AVSpeechSynthesizer | Kokoro (no ru/uk) |

## Migration from the MVP

- **Config 1:1:** the same YAML format (`source`, `target`, `audio.mixer`,
  `engine`). `target.language ∈ {ru, uk}`, voice ↔ language, gains [0, 1].
- **Interfaces 1:1:** capture → VAD → STT → MT → TTS → mixer. Protocols
  first, then implementations. Do not copy Python implementations —
  rewrite behind the protocols.
- **Mixer:** the same formula, `source` defaults to 0.0 (see
  `docs/audio.md`).

## UI (minimum)

- Source-app selection (per-app via Core Audio Taps; fallback — all
  audio via ScreenCaptureKit/BlackHole).
- Source language (or auto), target language `ru`/`uk`, voice.
- Mixer: 3 sliders (master/source/translation) + level indicator.
- Works without Python/Ollama — the Phase 2 acceptance criterion.

## Traps

- **D12: FluidAudio does not fit** — v0.9.1 is Parakeet/TDT only
  (English). Native STT = WhisperKit v1.2.0
  (`WhisperKitConfig(model:downloadBase:)`, models
  `openai_whisper-small` and similar, `DecodingOptions(detectLanguage:true)`,
  `TranscriptionResult.language`). `small` measured: 0.44 s on a 2 s
  phrase, disk load 7.6 s, first download 115 s.
- **Core Audio Taps from Swift:** `CATapDescription(stereoGlobalTapButExcludeProcesses: [])` /
  `(stereoMixdownOfProcesses: [AudioObjectID])` (the Swift overload takes
  `[AudioObjectID]`, not `[NSNumber]`), then
  `AudioHardwareCreateProcessTap`, private aggregate
  (`kAudioAggregateDeviceTapListKey`), IOProc, `MonoResampler`.
  Functions are marked `@available(macOS 14.2)` — wrap in `#available`.
  App list: `kAudioHardwarePropertyProcessObjectList` +
  `kAudioProcessPropertyIsRunningOutput` (0 when nothing is playing).
- **Core Audio Taps isExclusive:** a global tap requires
  `isExclusive = true`, per-app — `false`; otherwise silence (verified
  both ways).
- **Global tap self-capture:** the global tap hears its own app output
  (the translation is recognized again → loop). Exclude its own
  process: `CATapDescription(stereoGlobalTapButExcludeProcesses: AudioApps.objectIDs(forPID: getpid()))`.
- **App (P02_06):** xcodegen (`App/project.yml`), SwiftUI
  `MenuBarExtra(.window)` + `Settings` + `Window(onboarding)`; the
  "Screen Recording…" TCC permission is granted **per binary**
  (the CLI terminal and the `.app` are different entries).
  Localization: `Localizable.xcstrings` 73 keys × 9 locales, keys are
  Russian literals (`CFBundleDevelopmentRegion: ru`), draft
  translations — `scripts/localize.py` (dev-time only).
- **WhisperKit STT model load** at startup takes 9–54 s (CoreML) —
  `Pipeline.start()` starts the tap AFTER model and output load,
  otherwise capture "hangs" without sound for the whole load.
  Tap aggregate format: 48k/2ch interleaved (flags=9); SCKit —
  non-interleaved (flags=41).
- **VAD = FluidAudio Silero VAD (CoreML, D14):** sherpa-onnx SwiftPM
  v2.0.4 pulls onnxruntime-libs whose zip does not unpack in SwiftPM
  (broken `Resources` symlink) + 146 MB per platform.
  `VadManager(modelDirectory:)` downloads the model into
  `<dir>/Models/<repo>`; `processStreamingChunk` does not cut
  `maxSpeechDuration` — implement the cap yourself; the model downloads
  once (~5 s), then 0.05 s.
- **SCKit:** `CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer`
  only with `bufferListSizeNeededOut` (otherwise -12737);
  `AudioCapture.start/stop` async (a blocking `semaphore.wait()` in an
  async context hangs).
- **TTS (D13) = AVSpeechSynthesizer into buffers**
  (`write(_:toBufferCallback:)`): there is no final empty buffer →
  finish on idle 0.15 s (buffers ≤7 ms); callbacks arrive on the main
  run loop (in the CLI spin `RunLoop.main.run`); reuse the synthesizer
  (1st write ≈1 s, warm ≈0.1 s); in a compiled binary only compact
  voices are visible (ru Milena, uk Lesya).
  sherpa-onnx 2.0.4 removed espeak-ng (PR #4055) → Piper in Swift is
  not "out of the box".
- **Taps/SCKit permissions — one grant** "Screen Recording & System
  Audio"; `CGPreflightScreenCaptureAccess()` /
  `CGRequestScreenCaptureAccess()`, deep-link
  `x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture`.
  In the CLI macOS attaches the permission to the terminal host
  (WezTerm).
- **Dead default aggregate:** if the AirPods are off,
  `S2STrabslator Multi-Output` does not play (`afplay` → -10875). The
  test player `s2st play --device "MacBook Pro Speakers"` sets
  `kAudioOutputUnitProperty_CurrentDevice` on AVAudioEngine without
  changing system settings.
- **Yams:** `Yams.dump` writes Double as `1e+0`, and `Yams.load` reads
  it as a string → round-trip breaks. Use `YAMLDecoder`/`YAMLEncoder`.
- Swift 6 strict concurrency: `Task { ... }` cannot capture a `var` —
  pass the result via an `@unchecked Sendable` box; `NSLock.lock()` in
  async is forbidden — `lock.withLock {}`.
- The Apple Translation framework requires the user to download
  language packs — handle "pack not downloaded" as a normal state.
- ScreenCaptureKit/Taps require the Screen Recording permission: the
  first launch must guide the user to Settings, not crash.
- Do not pull in cloud keys: local-first stays on the native stage.

## Piper TTS in Swift (P03_05)

- `brew install espeak-ng` (1.52, headers
  `/opt/homebrew/include/espeak-ng`, dylib `/opt/homebrew/lib`, data
  `/opt/homebrew/share/espeak-ng-data`) + vendored ONNX Runtime 1.32
  (`native/Vendor/onnxruntime`, 47 MB dylib, no xcframework needed —
  `headerSearchPath` + `linkerSettings: .unsafeFlags`).
- espeak-ng is **not thread-safe** (global voice/tables) — wrap every
  call in a pthread mutex, otherwise parallel tests crash with SIGSEGV.
  In 1.52 there is no `espeak_TextToPhonemesWithTerminator` — detect
  the terminator from the consumed text fragment.
- VITS model: inputs `input` int64 [1,n], `input_lengths` int64 [1],
  `scales` float32 [noise_scale, length_scale, noise_w], optional
  `sid`; output float32 22050 Hz → resample to 16 kHz.
  `length_scale` is linear in duration, clamp 0.7–1.4.
- `phonemes → ids`: `^ _ <phoneme> _ … $`, phoneme_id_map from
  `*.onnx.json`, NFD decomposition, `(lang)`-insertion filter,
  `vowel_clusters` from the json.
- **Latest-only mailbox instead of AsyncStream in real time:** if the
  processor lags behind capture (STT+MT+TTS 2.3–2.7 s vs the 2.05 s
  phrase interval), `AsyncStream` accumulates a backlog that drains for
  15–23 s after silence. Fix with a one-slot mailbox (`yield`
  overwrites an unprocessed phrase, `next()` waits for the fresh
  chunk): tail ≤ 1 phrase (4–5 s), the voice does not fall behind the
  source. Implemented in `Pipeline.swift` (`PhraseMailbox`, NSLock +
  CheckedContinuation).
- **Piper auto-speed — accelerate only:** dragging short phrases to
  chunk length (scale 1.14) is heard as "slowdown", while long phrases
  hit the 0.7 clamp floor (3.58 s → 2.87 s, still +40 % vs source) —
  the model has a duration floor: 0.5→3.09 s vs 0.7→3.81 s (+19 % speed
  with intelligibility loss). Therefore re-synthesize only when
  `duration / target > 1.10`; short phrases play at natural pace.
  Diagnostics: category `piper`, `log show --info`.
- **`log show` without `--info` hides `os.Logger.info`:** only
  `warning`/`error` are visible by default; pipeline diagnostics
  (capture/process/translation) are written via `debugLog` (`.info`) —
  read only with `log show --info --predicate 'subsystem == "local.s2st.translator"'`.
- **Identity when source == target:** in `Pipeline.process` after
  `emit(.transcript)` there is `if targetLanguage == sourceLanguage {
  return }` — translation and voice are deliberately skipped (the
  original is already audible). "Transcript exists, no voice" on a
  Russian video with `target.language: ru` is NOT a bug, it is identity;
  change the target language in Settings → "Translation language"
  (packs `ru→uk`/`en→uk` are already installed; there is a risk of
  `translationd` crashing on the uk pack — see below).
- **Diagnostics of pipeline events in the app:** `os.Logger(subsystem:
  "local.s2st.translator", category: "pipeline")` in `AppState.handle` —
  read via `log show --predicate 'subsystem == "local.s2st.translator"'`;
  without this, "text runs, no sound" is impossible to debug.
- **TCC reset:** every rebuild resets Screen Recording/AudioCapture
  permissions even with the self-signed cert `S2ST Self-Signed`
  (`authValue=2` after rebuild) — only Apple/Developer ID would
  persist; workaround `tccutil reset ScreenCapture local.s2st.translator`
  (+ `AudioCapture`) → the app prompts → the user enables in BOTH
  lists (macOS 26: "Screen & System Audio Recording" and the lower
  "System Audio Recording Only" / `kTCCServiceAudioCapture`).
- **Ukrainian translation pack crashes system `translationd`**
  (`SIGABRT`, `EmbeddedAcousticRecognition kaldi::ESNetworkPlan::LoadNetwork`
  → `KaldiErrorMessage`) on macOS 27.3; after the crash `translationd`
  will not restart (`launchctl` status −6) and even `en→ru` stops.
  Workaround: reboot / remove+re-add Ukrainian in "Translation
  languages…"; en→ru and es→ru confirmed working.

## Screenshots of the UI (README) — done 2026-12-28

`docs/screenshots/{popover,settings,onboarding}.{en,uk}.png`, embedded in `README.md`
(English set) and `README.uk.md` (Ukrainian set).

- **Accessibility is what unlocks UI automation on this Mac.** On macOS 27 the old
  Accessibility permission lives under Privacy & Security → "System & App Protection
  Override" (add `/Applications/WezTerm.app` with `+`, then confirm "Allow System & App
  Protection Override"). Check with `AXIsProcessTrusted()` in a Swift helper —
  `osascript ... System Events` only works after that.
- **The S2STranslator menu-bar icon is usually hidden in the overflow**: the bar shows
  an `AXButton` "Show Hidden Menu Bar Items" (pid `MenuBarAgent`). Press it
  (`AXUIElementCopyElementAtPosition` at the bar, `kAXPressAction`), then find the
  element whose pid is the app's (`AXUIElementGetPid` from a scan of the bar), press or
  `CGEvent`-click its centre → the popover window appears (`CGWindowList` layer ≈ 101,
  320 pt wide). `screencapture -x -o -l <windowID>` grabs just that window (2× retina).
  Restore the bar afterwards (press the "Hide Menu Bar Items" button).
- **Settings**: press the gear button in the popover (`AXButton` description is the
  SF Symbol name: "Gear Shape" / "Форма Шестірні"), then the toolbar `AXButton`s have
  titles `General/Languages/Audio/About` (uk: `Основні/Мови/Звук/Про програму`).
  The General/Audio forms scroll — a screenshot cuts the last section.
- **Live transcript in the popover**: restart the pipeline first (press Stop then
  Start) — that resets `LanguageTracker` to auto, otherwise the tracker stays locked on
  the language of whatever video was playing. Then `say -v Samantha "..."` and poll
  `osascript -e 'tell application "System Events" to tell process "S2STranslator" to get value of every static text of group 1 of window 1'`
  every 0.2 s until the phrase appears; `screencapture -l` immediately (the next
  (hallucinated) phrase overwrites it within ~2 s).
  **Trap (fixed 2026-12-28)**: Stop/Start mid-transcription used to leave a stale
  `errorMessage` banner ("Speech recognition error: … CancellationError"): WhisperKitSTT
  wrapped `CancellationError` into `STTError.transcriptionFailed`, `Pipeline.process`
  emitted it as `.error`, and `AppState` never cleared `errorMessage`. Now
  `WhisperKitSTT.transcribe` rethrows `CancellationError`, `Pipeline.process` swallows it,
  and `startPipeline()`/`stopPipeline()` reset `errorMessage = nil`.
- **Onboarding** only shows when Screen Recording is missing. Don't revoke the real
  app's permission: copy the bundle to `/tmp/S2STShots.app`, set
  `CFBundleIdentifier local.s2st.translator.shots` with `PlistBuddy`,
  `codesign --force --deep -s -`, `open` it (optionally
  `open -a /tmp/S2STShots.app --args -AppleLanguages "(uk)"`), shoot the "Ласкаво
  просимо"/"Welcome" window, `pkill -f /tmp/S2STShots.app`.
- **App UI language** is the app-level default `local.s2st.translator` →
  `AppleLanguages` array (Settings writes it): `defaults write local.s2st.translator
  AppleLanguages -array en` + relaunch; restore `uk` after. A fresh copy with a new
  bundle id picks the system language (en-US first → English).
- **Verify a screenshot without own vision**: OCR it with `tools/ocr.swift` (macOS
  Vision `VNRecognizeTextRequest`, ru/uk/en), and/or ask the local vision slot
  `muse-glimmer-1.5-30b-vision-262k` via `http://100.65.73.101:8080/v1/chat/completions`
  (base64 `image_url`; the aorus hostname sometimes fails to resolve over MagicDNS —
  use the IP).
- **Localization gap — fixed 2026-12-28**: 10 strings used in `SettingsView` were absent
  from `Localizable.xcstrings` and rendered in Russian in every UI language
  (`Голос`, `Запуск`, `Запускать при входе в систему`, `Лучший автоматически`,
  `Не поддерживается`, `Распознавание речи`, `Скачать пакет`, `Установлен`,
  `— папка голосов Piper (можно открыть в Finder).`, and the interpolated
  `Сейчас доступен: \(voice.name) …`). All added with en/uk/ru; the interpolated one was
  turned into a plain key `Сейчас доступен:` + concatenation in code (a Swift
  interpolation can't be a catalog key). Detection: scan Sources for Cyrillic string
  literals that are not in the catalog. 18 keys were also missing de/fr/es/pt/zh-Hans/ja
  (`localize.py` gets HTTP 429 from the Google endpoint) — filled by hand.
  The rebuild that shipped this SURVIVED TCC (`bootstrap: permissionGranted=true`), so
  the old "every rebuild resets TCC" rule is not guaranteed — check the log first.

## In-app Piper voice downloads (P03_06, 2026-12-28)

- `S2STCore/TTS/PiperVoiceCatalog.swift` — 193 voice ids from the HF model
  API (`https://huggingface.co/api/models/rhasspy/piper-voices` → siblings),
  grouped by language; `Voice(id:)` parses `<locale>-<name>-<quality>` and
  derives `repoPath = <lang>/<locale>/<name>/<quality>/<id>`. Verified for
  all 193 ids (0 mismatches). All 19 Apple Translation languages the app
  offers have ≥ 1 Piper voice.
- `S2STCore/TTS/PiperVoiceDownloader.swift` — fetches `<id>.onnx.json`
  first (fails fast on a bad id), then the `.onnx` with progress
  (`URLSession.shared.download(from:delegate:)` + `didWriteData`, throttled
  to 1 % steps) into `AppPaths.voicesDir`, atomic (tmp → move), skips
  existing files. URLs are percent-encoded with `.urlPathAllowed` —
  `pt_PT-tugão-medium` is a real catalog id with a non-ASCII letter.
- `AppState.downloadPiperVoice` sets `voiceDownloadProgress[id]`, then
  `piperInstance.reloadVoices()`, bumps `voicesRevision` and selects the
  new voice in `config.target.voice`. UI: Settings → Languages → "Голос
  Piper" — a plain visible list of catalog voices for the target language
  (installed → green "Скачано", downloading → ProgressView + %, otherwise a
  "Скачать" button). A `DisclosureGroup` was tried first and dropped:
  clicking its AXDisclosureTriangle/AXPress did nothing in a Form, and a
  hidden list is undiscoverable anyway.
- Downloading from HF via URLSession works but the CDN gives ~2.4 MB/s
  here (a 63 MB voice ≈ 26 s) — do not treat "progress still 0% after 8 s"
  as a hang. Test voice used: `ru_RU-irina-medium`.
- System (AVSpeech) voices still cannot be downloaded by a third-party app;
  Settings points to Spoken Content → Manage Voices.

### TinyASR STT engine (P03_08, 2026-12-28)

- **Integration:** `native/Sources/CTinyASR/` (C target: `ctinyasr.h`
  includes vendored `tinyasr.h` + `tinylid.h`, plus an anchor
  `ctinyasr.c` — SwiftPM will not produce an object for a header-only
  target: "Build input file cannot be found: CTinyASR.o"). `Package.swift`
  links `Vendor/tinyasr/lib/libtinyasr.a` via `-L… -ltinyasr`;
  `native/scripts/fetch_tinyasr.sh` builds the lib (cargo, 14 s) and
  downloads the packs into `~/Library/Application Support/
  S2STranslator/Models/TinyASR/` (en-ru-uk.tzf 38 MB, tinylid.bin 4.4 MB,
  silero_vad.onnx 2.2 MB). Vendor is gitignored.
- **Header search path trap:** `.headerSearchPath("../../Vendor/...")`
  and even `.unsafeFlags(["-I…"])` in `cSettings` did not reach the
  module-map build (clang dependency scanning: `'tinyasr.h' file not
  found`) → the two upstream headers live in
  `Sources/CTinyASR/include/` (GPL-3.0 header, see
  `THIRD_PARTY_LICENSES.md`).
- **API shape:** `tinyasr_load_file(asr, vad, err, len)` → `OpaquePointer`;
  `tinyasr_file_new(m, lang, 4, …)` (file = full-context pass, one
  language per call — never guesses); `tinyasr_file_push` + drain
  `tinyasr_file_next` (JSON array of `{text,start,end}`) + `finish` +
  drain; `tinyasr_set_threads(m, sysctlbyname("hw.perflevel0.physicalcpu"))`;
  `tinylid_load(bytes,len)` + `tinylid_set_vad(bytes,len)` + `tinylid_speech`
  + `tinylid_detect(…, "en,ru,uk", code, 32, &p)`. `language == "auto"`
  → tinylid, else pass the code.
- **Config:** `engine.stt: whisperkit | tinyasr` (default whisperkit;
  `mlx-whisper` accepted as MVP alias → WhisperKit). `tinyasr` rejects
  `source.language` outside auto/en/ru/uk in `Config.validate`. `STT`
  protocol now has `load()`; `Pipeline` holds `any STT`.
- **Settings:** «Распознавание речи» → engine Picker, status + «Скачать
  (39 МБ)» (`TinyASRModelDownloader`: HF → `/usr/bin/gunzip -dc` → atomic
  move). Localizable keys added for en/uk/ru.
- **Stage 1 numbers** (23-phrase corpus, 8 threads, beam 4): WER ru 0 % /
  uk 5.45 % / en 1.85 % (WhisperKit small 3.70/7.27/0.00, turbo
  1.85/5.45/1.85); 0.080 s per phrase vs 0.36 s small / 1.73 s turbo;
  load 0.12 s vs 52–241 s; RSS ~90–104 MB; tinylid 23/23 correct.
  Live pipeline cascade with tinyasr: 0.22–0.39 s per phrase
  (STT+MT+TTS). GPL-3.0-or-later for lib + models.

### Direct speech-to-speech (P03_07 Stage 3, 2026-12-28)

- **Local track closed at G1**: SeamlessM4T v2 (fairseq2 0.2.1 /
  torch 2.2.2 — the only installable combo; Python 3.14 has no
  fairseq2 wheels, `seamless_communication` pins both, pin
  `torchaudio==2.2.2`) generates degenerate loops on MPS
  (float32/float16, ±NGramRepeatBlockProcessor) and is RTF 3.4× on
  CPU (34.4 s / 10 s phrase). fairseq2 0.8.1 + torch 2.9.1 breaks
  `seamless_communication` imports (`FileAssetMetadataProvider`
  removed). fairseq2's `m4t_predict` is CUDA-or-CPU only; checkpoints
  land in `~/.cache/fairseq2/assets/<sha1(uri)[:24]>/<basename>` —
  pre-seed with aria2 (single-threaded HF download ~1.5 h).
- **Shipped: Gemini Live Translate** (`gemini-4-live-translate`,
  `engine.mode: direct`, `engine.s2s_backend: api` only). Pipeline
  direct mode = ONE continuous session (`GeminiLiveStream`): capture
  chunks feed base64 Int16 16 kHz PCM straight into `realtimeInput`
  (no VAD slicing — a per-2 s-phrase translation sounded like chopped
  fragments); output `serverContent.modelTurn.parts[].inlineData`
  (24 kHz Int16) → persistent `MonoResampler` → 16 kHz `onAudio`,
  auto-reconnect after the 120 s idle close. `GeminiLiveTranslate`
  (per-phrase, silence-based end) stays for CLI `s2st s2s`.
  URL: `wss://generativelanguage.googleapis.com/ws/.../BidiGenerateContent?key=…`
  only (extra query params → 1007). Send JSON as `.string` frames,
  not `.data`.
- **The model never sends `turnComplete`** (confirmed with the
  official `google-genai` SDK too): it streams speech at realtime
  pace, then streams silence forever at 0.25 s/chunk (12000 B).
  Phrase end = 4 silent chunks (rms ≤ 50 on Int16 scale) in a row
  after speech was seen; trim trailing silence. If no speech starts
  within 5 s after `audioStreamEnd` (input already target language →
  echo off; or silence) return `[]` instead of waiting for timeout.
- **WebSocket URL must carry only `?key=`**: `alt=json&encoding=proto`
  makes the server close with 1007 `Unknown name "encoding"` (looks
  like a confusing "Socket is not connected" on receive). Send only
  after `URLSessionWebSocketDelegate.didOpenWithProtocol` (`SocketOpener`
  continuation) — `send` before `didOpen` fails with "Socket is not
  connected". Verify with curl-free probe: `s2st s2s … --validate`
  waits for `setupComplete`.
- **`Data` slices are not 2-byte aligned**: `bindMemory`/`.load(as:)`
  traps (`load from misaligned raw pointer`). Use `loadUnaligned`
  in RMS helpers and in `WAVFile.read` (crashed on some WAVs).
- Live numbers (2026-12-28): ru 10 s → 8.25 s uk speech, en 7 s →
  5.75 s; pipeline direct mode 2.5–3.0 s/phrase (5 phrases, no errors).
  Settings UI: «Отримати API-ключ…» → paste field (roundedBorder
  TextField + «Вставити з буфера») → «Зберегти» → «Перевірити ключ»
  («Ключ робочий»).
- **Key only in Keychain** (`KeychainAPIKeyStore`, service
  `local.s2st.translator`, account `gemini-api-key`); never in
  config/logs. Settings → Translation mode: Get API key button
  (aistudio.google.com/apikey), visible roundedBorder `TextField` +
  «Вставити з буфера» + Save, Validate (setup handshake via
  `GeminiLiveTranslate.validate`), Delete. CLI: `s2st s2s --file …
  --target uk [--out …] [--validate]`. Pipeline direct branch skips
  VAD/STT/Piper load and emits no transcript events (streaming mode
  emits no `.spoke` either). Free tier confirmed; `ru`/`uk` supported.
- **Diagnosis 2026-12-28 ("перевод перестал работать, обрывки фраз")**:
  the running Pipeline had been created before a Settings change
  (mode direct → cascade) — `Pipeline` reads config once at Start,
  so the old direct pipeline kept running; and before that, per-phrase
  direct mode chopped 2 s VAD slices into fragments. Fixes: AppState
  `requiresPipelineRestart` + debounced auto stop/start on engine /
  mode / language / device changes; `Config.loadRepairing` repairs a
  stale voice id (language ru + uk_UA voice) instead of resetting the
  whole config to defaults; `SettingsView` resets the voice on target
  language change; `PhraseMailbox.yield` no longer leaves a phrase in
  `latest` when it was already handed to a waiter (the phrase was
  processed twice).

### Voice catalog filter + preview (2026-12-28, follow-up)

- **Filter**: `AppState.voiceCatalogFilter: VoiceCatalogFilter` (`.target` default,
  `.language(code)`, `.all`) drives `voiceCatalogVoices`; Picker "Язык голосов" offers
  "Как язык перевода (RU)" (follows config.target.language), every catalog language
  with its count, and "Все языки (193)". Row install state must be checked per voice
  (`isPiperVoiceInstalled(voice)` — `piperVoiceIDs(for: voice.language)`), not via the
  target language, otherwise the all-languages view lies. A downloaded voice is
  auto-selected only when `PiperVoiceCatalog.voice(id:)?.language == targetVoiceLanguage`
  (downloading an en voice while targeting ru must not clobber `target.voice`).
- **Preview**: `AppState.previewSelectedVoice()` synthesizes `VoiceSample.text(for:)`
  (19 Apple languages + English fallback) with the selected voice — Piper
  `synthesize(voiceID:)` or `SpeechSynthesizerTTS` depending on `engine.tts` — and plays
  it via a separate `AudioOutput` (not the pipeline's). Logs
  `preview: engine=… voice=… samples=…`. Button "Прослушать голос" in both engine
  branches; disabled when no voice / already previewing.
- **UI automation gotchas met here**: the Settings window can be *behind* the terminal
  even after `NSRunningApplication.activate` — raise it explicitly with
  `AXUIElementPerformAction(window, kAXRaiseAction)` (via System Events only
  `set frontmost` did not stick). SwiftUI `Form` rows off the visible scroll area are
  still in the AX tree but `AXPress` on them does nothing — scroll them into view
  first (the window kept moving between runs, so re-read the frame before clicking).
  To pick an item in a SwiftUI `Picker` (popup menu): click the popup and press the
  `AXMenuItem` **in the same process** (a separate shell command deactivates the app
  and the menu closes) — see /tmp/ax_menu_select pattern: activate → raise → find
  `AXPopUpButton` by its value → CGEvent click its center → walk `AXWindows` children
  for `AXMenuItem` with the wanted title → `AXPress`.
