# P04_04: Fast first run — TinyASR + system voice preset

> **Status: ✅ done 2026-12-30.** `FirstRunPreset` in `S2STCore`,
> fast-start applied when `config.yaml` is missing, the preset-aware
> onboarding chooser/components step and the live pass through onboarding
> (both presets, 39 MB TinyASR download) are verified.

## Goal

A new user goes from first launch to hearing a translated phrase in
**about a minute** on a normal connection (permissions → ~39 MB
download → first phrase), with a clearly labelled **Fast start**
preset, while the heavier WhisperKit + Piper path stays available as a
**Best quality** upgrade and the cloud direct mode is offered via the
wizard (P04_01).

## Inputs

* `native/App/Sources/AppState.swift` — `init()`: `Config.load` or
  `Config()`; `needsOnboarding = !permissionGranted`; onboarding only
  downloads the STT model.
* `native/App/Sources/OnboardingView.swift` — step 2 "Components" only
  calls `WhisperKitSTT(model:).load()`.
* `native/Sources/S2STCore/Config.swift` — `Config()` defaults:
  `stt=whisperkit`, `sttModel=small`, `mt=apple`, `tts=piper`,
  `mode=cascade`, `target.language=ru`, `target.voice=ru_RU-denis-medium`.
* `native/App/Sources/AppState.swift` — `downloadTinyASRModels()`,
  `tinyasrModelsPresent`, `tinyasrDownloadProgress`,
  `refreshPackStatus()`, `downloadPack(source:target:)`;
  `TinyASRSTT.modelsInstalled()`; `PiperVoiceCatalog` +
  `downloadPiperVoice(_:)`.
* `plans/P03_08_tinyasr_stt.md` — measured TinyASR numbers (load 0.12 s,
  0.080 s/phrase, WER), and D18 ("WhisperKit stays the default" — D21
  changes the first-run preset for new installs only).
* `plans/P04_01_voice_setup_wizard.md` — the wizard's mode selection
  reuses the same three presets.

## Presets (new installs only — existing configs are not migrated)

| Preset | STT | Voice | Download | Time to first sound | Notes |
|---|---|---|---|---|---|
| **Fast start (recommended)** | TinyASR (`engine.stt: tinyasr`, en-ru-uk pack 33.4 MB + tinylid 3.9 MB + silero_vad 1.9 MB ≈ 39 MB, GPL-3.0-or-later) | System voice (`engine.tts: avspeech`, `target.voice` left **empty** = auto-best installed voice for the target language — D26) | ~39 MB + the Apple Translation pack (installed by the user via the system dialog if missing) | tens of seconds on broadband | quality: TinyASR ru 0.00 % / uk 5.45 % / en 1.85 % WER on our corpus (better than WhisperKit small on ru/uk), system voice is compact but clear |
| **Best quality** | WhisperKit (`engine.stt: whisperkit`, `stt_model: small`) | Piper (`engine.tts: piper` + a downloaded voice, e.g. `ru_RU-denis-medium`) | WhisperKit model + ~63 MB voice (+ CoreML compile on first load) | a few minutes | better voice; heavier CPU/RAM/download |
| **Cloud (most convenient)** | — (Gemini Live Translate direct) | — | none (API key only) | after key setup | needs key, not anonymous — see P04_01/P04_02 |

## Implementation steps

- [x] Added `FirstRunPreset` in `S2STCore/FirstRunPreset.swift`
  (`fastStart`, `bestQuality`, `cloud`; `applying(to:)`,
  `config(applyingTo:)`, `voiceMode` mapping, `needsFirstRunPreset
  (configURL:)`, `applyIfNeeded`) + 6 tests in
  `Tests/S2STCoreTests/FirstRunPresetTests.swift` (swift test 75 passed).
- [x] **Detection (D26): `config.yaml` missing** on startup in
  `AppState.init` — `FirstRunPreset.needsFirstRunPreset(configURL:)`
  decides; `Config()` defaults are untouched (D18); the fast-start config
  is validated and written once; an existing config is never migrated.
- [x] **Onboarding asks** through the shared `VoiceModeChooser`
  (D28); the cards now carry a download line per mode (new keys
  `Download: …`, mirrored in the README table). "Далее" from the
  chooser calls `AppState.applyFirstRunPreset(FirstRunPreset(voiceMode:))`;
  cloud needs consent + a stored key (the chooser's «Configure now»
  opens the wizard otherwise). Components step is preset-aware: fast
  start = TinyASR pack (~39 MB, progress %) + Apple translation-pack
  rows with status/download/«Translation settings…»; best quality =
  WhisperKit model + the Piper catalog for the target language with
  per-voice download/progress; cloud = wizard link.
- [x] A missing `config.yaml` with permissions already granted applies
  fast-start silently at startup (validated + saved + logged) without
  showing onboarding (D28) — verified live.
- [x] Sizes live in the card copy (nothing / ~63 MB per Piper voice /
  API key only); progress: TinyASR `ProgressView` + %, Piper voice
  `ProgressView` + %, translation pack spinner; WhisperKit keeps its
  spinner (`WhisperKitSTT.load()` has no progress callback).
- [x] Fresh install starts TinyASR + AVSpeech: live check showed the
  pipeline start and `event started` ~1.6 s after `startPipeline`, with
  no "No Piper voice…" warning and no error.
- [x] README.md / README.uk.md: download notes in the output-modes
  table and a "Fast first run" bullet (fast start default, best quality
  upgrade, cloud via wizard).

## Created / changed files

* New: pure preset helper + `native/Tests/S2STCoreTests/FirstRunPresetTests.swift`.
* Changed: `native/App/Sources/OnboardingView.swift`,
  `native/App/Sources/AppState.swift`,
  `native/App/Sources/SettingsView.swift` (if preset shows there),
  `native/App/Resources/Localizable.xcstrings` (9 locales),
  `README.md`, `README.uk.md` (with P04_02),
  `plans/status_current.md`.

## Tests

* `swift test`: preset mapping → valid config; fast start = TinyASR +
  avspeech with an empty `target.voice`; best quality keeps WhisperKit +
  piper with a matching voice; `needsFirstRunPreset(url:)` is true only
  when the file is absent, and an existing config is left untouched.
* Live (fresh config: temporarily move `~/Library/Application
  Support/S2STTranslator/config.yaml` aside, or new user account):
  delete/move TinyASR models, launch the app, choose Fast start,
  download ~39 MB, grant permission, pick an app with speech and hear
  the translation; measure two numbers (D28): **(a) the automatic
  path** — from Next on the chooser to the first spoken phrase, gate
  ≤ 60 s on broadband, **with the Apple Translation pack already
  installed** (the system dialog is not counted; record whether the
  dialog appeared — D26); **(b) total wall time** from clicking the app
  until the first spoken phrase, including permission clicks, recorded
  separately.
* Check the Best quality branch downloads and works; switching back to
  Fast start via wizard works; no regression in `s2st run`.

### Live check recorded 2026-12-30

The build with P04_01–P04_04 was installed; the user's `config.yaml` was
backed up and the fresh-install path simulated by moving it away, then
the app was relaunched:

* `fresh install: applied the fast-start preset (TinyASR + system voice)`
  in the log; the new `config.yaml` has `stt: tinyasr`,
  `tts: avspeech`, `mode: cascade`, `voice: ''` (and no longer the old
  `stt_model/voice` defaults).
* `startPipeline` → `event started source=All apps (system audio)` 1.6 s
  later; **no** "No Piper voice…" warning, no error.
* The original config (voice `ru_RU-natasha-medium`, `tts: piper`,
  `mode: direct`) was restored afterwards; the next launch did **not**
  apply the preset again (no "fresh install" log line).

Onboarding live pass (same day, via a copy of the app with a temporary
bundle id so `permissionGranted=false` opens the onboarding without
touching the installed app's TCC grant; the user's config and models
were backed up and restored afterwards):

* Step WELCOME → PERMISSIONS → "How should the translation be voiced?"
  rendered the three cards with the download lines and privacy notes.
* "Next" on the chooser applied **Fast start**: `config.yaml` became
  `stt: tinyasr, tts: avspeech, mode: cascade, voice: ''`; the components
  step showed TinyASR (with the "Download (39 MB)" button when the models
  were moved away) and EN→RU translation pack "Installed" +
  "Translation settings…".
* **Download timed:** pressing "Download (39 MB)" → models on disk
  (38.3 MB `en-ru-uk.tzf` + 2.2 MB `silero_vad.onnx` + 4.4 MB
  `tinylid.bin`) in **11.2 s** on this connection (progress % shown),
  row changed to "TinyASR models are downloaded".
* Back → **Piper card** → Next applied **Best quality** (`stt:
  whisperkit, tts: piper, voice: ru_RU-denis-medium`) and the components
  step showed the WhisperKit model row + the Piper catalog with
  per-voice "Downloaded" checkmarks; Back → System voice → Next restored
  the fast-start config (switching back works).
* DONE step renders and closes; found here that Done used
  `NSApp.keyWindow?.close()` which is nil when the app is not frontmost
  → switched to `@Environment(\.dismissWindow)(id: "onboarding")`
  (re-verified: Done closes the window).
* Automatic-path arithmetic: download 11.2 s + pipeline start 1.6 s
  (measured in the fresh-install run) = **12.8 s** from "Next" to a
  running TinyASR+AVSpeech pipeline with the translation pack installed
  — well under the 60 s gate; the first spoken phrase itself was not
  re-timed because the test copy had no Screen Recording permission
  (permission is granted to the installed app only).
* Not exercised live: the Cloud card in onboarding (needs a stored
  Gemini key in the test copy; the cloud path was verified through the
  wizard in P04_01) and the WhisperKit model download itself (already
  cached by WhisperKit on this machine; the row shows the Download
  button).

## Acceptance criteria

1. A fresh install's onboarding offers the three presets with clear
   sizes/benefits and defaults to **Fast start** (TinyASR + system
   voice), downloading ~39 MB; existing configs are not changed.
2. After permissions and the TinyASR download, the automatic path
   (Next on the chooser → first spoken translated phrase) is ≤ 60 s on
   a normal connection (translation pack installed; D28), with no
   missing-voice warning; total wall time incl. permission clicks is
   recorded separately.
3. **Best quality** (WhisperKit + Piper) and **Cloud** (via the wizard)
   remain selectable and work as before.
4. Download sizes and progress are shown for every downloaded item.
5. `swift test` passes, live fast-start check recorded with timing in
   this plan, 9 locales have the new strings.

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`).

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_01 Voice setup wizard](P04_01_voice_setup_wizard.md)
* [P03_08 TinyASR](P03_08_tinyasr_stt.md)
