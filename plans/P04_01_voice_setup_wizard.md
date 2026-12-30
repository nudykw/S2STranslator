# P04_01: Voice / output setup wizard (launchable at any time)

> **Status: ✅ done 2026-12-30** (code, tests, 9 locales, live Apply of
> all three modes through the wizard). Not clicked live: the menu-bar
> popover button (the status item lives in the macOS 26 overflow) and
> the onboarding step (needs a fresh onboarding run); both share the
> same `openWindow(id: "voice-wizard")` path as the verified Settings
> button.
> today the output engine is a bare `Picker` in Settings → General
> (`engine.tts`: AVSpeech / Piper) and the cloud mode is a separate
> `Picker` in "Translation mode" (`engine.mode`: cascade / direct), with
> the Gemini key section appearing only after switching to direct.
> `OnboardingView` has steps welcome → permission → download → done but
> does not offer any voice/mode choice at all.

## Goal

A **Voice setup wizard** that can be opened at **any time** — first
run, Settings, the menu-bar popover — walks through every way
S2STranslator can voice a translation, plainly states the **pluses and
minuses of each**, lets the user configure and hear the chosen one, and
applies it to the config.

The three output modes are the ones that exist in the product; the
wizard must present them honestly, including privacy:

| # | Mode (config) | What it is | Pluses | Minuses | Privacy |
|---|---|---|---|---|---|
| 1 | **System voice** — cascade, `engine.tts: avspeech` | macOS `AVSpeechSynthesizer` voices (ru: Yelena/Milena, uk: Lesya, …) | Works immediately, nothing to download, no key, no network; already part of macOS; low CPU/RAM | Quality is compact unless Enhanced/Premium voices are downloaded manually in System Settings → Spoken Content; fewer voices; sounds more robotic; app cannot download those voices itself | Local — audio never leaves the Mac |
| 2 | **Piper neural voice** — cascade, `engine.tts: piper`, `target.voice: <id>` | Local neural TTS (Piper ONNX + espeak-ng, bundled with the app) | 193 voices on `huggingface.co/rhasspy/piper-voices` (ru: 5, uk: 6), clearly more natural than compact system voices; offline after download; auto-speed to phrase duration; preview before use | Each voice is a download (~63 MB `medium`/`high` .onnx + json); needs the bundled ONNX Runtime + espeak-ng; a bit more CPU/RAM; a matching voice must be chosen and downloaded; espeak-ng is GPL-3.0-or-later (see `THIRD_PARTY_LICENSES.md`) | Local — audio never leaves the Mac |
| 3 | **Cloud direct speech-to-speech** — `engine.mode: direct` (`s2s_backend: api`) | Gemini Live Translate: speech in → translated speech out, no transcript | **The most convenient**: no models/voices to choose or download, natural voice-to-voice, free tier in Google AI Studio (no card), fast to set up | **Requires a Gemini API key** (stored in Keychain); needs internet; free-tier rate limits; no transcript/word-level control; no offline; Google's terms apply | **NOT anonymous: everything the app captures (all audio it hears) is sent to Google's cloud** |

The wizard must make the privacy line of mode 3 impossible to miss and
must require explicit consent before that mode can be applied (asked on
every Apply, nothing stored — D24). The existing Settings pickers stay
as they are: the wizard is an additional path, not a replacement (D24).

## Inputs

* `plans/0000_main.md` — D11 (minimal user actions, nothing bundled,
  packs/models download from inside the app with explanation and
  progress), D16/D17 (direct mode: opt-in, default off, key in Keychain,
  explicit audio-egress warning), D20 (this wizard + README voice modes),
  D21 (fast first run).
* `native/App/Sources/SettingsView.swift` — current engine pickers
  (lines ~49–57 mode, ~143–160 TTS picker, Gemini key section ~57–110,
  Piper voice catalog ~249–320, system voice picker ~296–320).
* `native/App/Sources/OnboardingView.swift` — current 4-step onboarding
  (welcome → permission → model download → done); no voice step.
* `native/App/Sources/S2STApp.swift` — scenes: `MenuBarExtra`,
  `Settings`, `Window(id: "onboarding")`; add `Window(id:
  "voice-wizard")`.
* `native/App/Sources/AppState.swift` — reusable state:
  `piperVoiceIDs(for:)`, `piperCatalogVoices(for:)`,
  `isPiperVoiceInstalled(_:)`, `downloadPiperVoice(_:)`,
  `previewSelectedVoice()`, `voicesForTarget`, `refreshVoices()`,
  `fixTargetVoice()`, `hasGeminiKey`, `geminiKeyField`,
  `saveGeminiKey()`, `deleteGeminiKey()`, `validateGeminiKey()`,
  `openGeminiApiKeyPage()`, `geminiKeyValidated`, `validatingGeminiKey`,
  `requiresPipelineRestart(old:new:)`, `schedulePipelineRestart()`,
  `persist()`, `needsOnboarding`.
* `native/Sources/S2STCore/Config.swift` — `engine.mode` (`cascade|
  direct`), `engine.tts` (`avspeech|piper`), `target.voice` (Piper id,
  `com.apple.*` AVSpeech id, or empty), `validate()` rules.
* `native/Sources/S2STCore/TTS/SpeechSynthesizerTTS.swift` —
  `SpeechVoice.Quality` (compact/enhanced/premium), `SystemVoices`.
* `native/Sources/S2STCore/TTS/PiperVoiceCatalog.swift`,
  `PiperVoiceDownloader.swift`, `VoiceSample.swift`.
* `native/Sources/S2STCore/S2S/GeminiLiveTranslate.swift`,
  `APIKeyStore.swift` — Keychain key store; cloud audio-egress warning.
* `native/App/Resources/Localizable.xcstrings` — 9 locales (en, uk, ru,
  de, fr, es, pt, zh-Hans, ja).

## Design

### Entry points (all launch the same window)

1. **Settings → General**: button "Voice setup wizard…" (and a
   short label showing the current mode, e.g. "Now: Piper — local").
2. **Menu-bar popover** (`MenuBarView`): a row/button "Voice setup
   wizard…" (near the gear), so the mode can be changed
   without opening Settings.
3. **Onboarding**: one step "How should the translation be voiced?" after
   permissions, built from the **same shared `VoiceModeChooser` view**
   as wizard step 2 (D28 — the three cards exist once; this replaces
   the doubled preset chooser that P04_04 would otherwise add). Its
   "Configure now" opens the wizard for the detailed configuration,
   Apply continues to the embedded configure step. There is **no**
   automatic first-run wizard open and **no** `voiceWizardSeen` flag
   (D28); the config is written only on an explicit Apply/confirm —
   cancelling leaves the fast-start preset.
4. Optional: app menu command "Configure voice…".

### Window and flow

`Window(id: "voice-wizard")` in `S2STApp` (same pattern as
`onboarding`), fixed size similar to Onboarding (e.g. 560×440), title
"Voice setup wizard". Steps (with Back/Next/Cancel, Cancel and
closing the window change nothing):

1. **Intro / current state** — one sentence about what the wizard
   configures; shows the mode currently in effect (system voice / Piper
   / cloud direct) and whether it is ready (voice downloaded? key
   saved?).
2. **Choose a mode** — the shared `VoiceModeChooser` view (reused by
   onboarding, D28): three cards (title, one-line summary, pluses,
   minuses, privacy line). The cloud card shows the warning in full
   ("The most convenient, but it requires an API key and is not
   anonymous: everything the app hears is sent to Google's cloud") plus a required
   checkbox "I understand that all captured audio goes to Google's
   cloud" before Next is enabled for it; re-confirmed on every Apply
   (no stored consent — D24). The current mode is
   pre-selected.
3. **Configure the chosen mode**:
   * **System voice**: `SystemVoices` picker for the target language
     (plus "Best automatically"), quality badge, current-best voice
     line, "Manage system voices…" deep link and "Refresh
     list", sample preview via `previewSelectedVoice()`.
   * **Piper**: language-filtered catalog (`PiperVoiceCatalog`,
     default = target language, option "All languages"), installed voices
     with checkmark, download button with progress
     (`downloadPiperVoice`), preview; selecting a downloaded voice
     writes `target.voice`.
   * **Cloud direct**: step-by-step key setup reusing the existing
     Settings controls — "Get an API key…" (`openGeminiApiKeyPage`),
     paste from clipboard, save to Keychain (`saveGeminiKey`), validate
     (`validateGeminiKey`, shows "Key works"), delete key; the
     consent checkbox from step 2 is shown again; informational note
     that Google AI Studio's free tier needs no card and that the key
     lives only in the Keychain.
4. **Summary / apply** — "Now: cascade, Piper, ru_RU-denis-medium" or
   "Now: direct speech-to-speech (cloud)", a "Test the voice" button
   (system/Piper) or "Test the key" (cloud), and **Apply**:
   * map the choice to config: system voice → `engine.mode = cascade`,
     `engine.tts = avspeech`, `target.voice` = selected `com.apple.*`
     id (or empty for auto-best); Piper → `engine.mode = cascade`,
     `engine.tts = piper`, `target.voice` = selected Piper id (must be
     installed and match the language); cloud direct →
     `engine.mode = direct`, `engine.s2s_backend = api` (keep
     `engine.tts` as it was, so switching back to cascade restores the
     local voice),
   * validate with `Config.validate()` and `persist()`,
   * if the pipeline is running, restart it with the new config
     (`schedulePipelineRestart`); extend `requiresPipelineRestart` to
     include `old.target.voice != new.target.voice` (today changing the
     voice of a running pipeline does not take effect until a manual
     restart, because `Pipeline` keeps its `config` struct),
   * close the window; on success the popover shows the new mode.
5. **Re-openable / idempotent**: opening the wizard later shows the
   current mode prefilled; Cancel never mutates the live config (edit a
   draft copy and commit only on Apply).

### Copy

All wizard strings (including the three cards' plus/minus lists and the
cloud privacy warning) are added to `Localizable.xcstrings` for all 9
locales. The **English values of those keys are the canonical copy**
(D24); the same wording — English and Ukrainian at minimum — is quoted
in the README section of P04_02 and summarized in `docs/engines.md`, so
a wording change is one diff across those three files.

## Implementation steps

- [x] Add a pure, testable mapping in `S2STCore`: `VoiceSetupMode`
  (`current(for:)` / `applying(to:voice:)` / `gate` + `apply(mode:to:
  voice:cloudConsent:hasGeminiKey:installedPiperVoices:)`, throws
  `VoiceSetupError`) in `native/Sources/S2STCore/VoiceSetup.swift`.
- [x] Moved the restart rule to `Config.requiresPipelineRestart(old:new:)`
  in `S2STCore` (now includes `target.voice`); `AppState.requiresPipelineRestart`
  delegates to it; covered by `VoiceSetupTests`.
- [x] Added `VoiceModeChooser` (shared three-cards view, D28) and
  `VoiceWizardView` (4 steps, draft state) in
  `native/App/Sources/VoiceWizardView.swift`; `AppState.previewVoice(engine:voice:)`
  + `installedPiperVoiceIDs` + `pendingWizardMode` added for the wizard.
- [x] Added `Window(id: "voice-wizard")` in `S2STApp`; opened on demand
  from Settings → General (with the "Now: …" line), the menu-bar popover
  and the new onboarding voice step (which hosts `VoiceModeChooser` +
  "Configure now"; no auto-open, no flag).
- [x] Apply = gate + validate + assign `state.config` (didSet persists
  and restarts a running pipeline); Cancel/close discards the draft.
- [x] Localized all new keys in 9 locales (English keys, D24);
  added the output-modes section to `docs/engines.md`; updated
  `plans/status_current.md`.
- [x] Live-verified the three modes through the wizard (see "Live check
  recorded 2026-12-30" below): system voice → `voice: ''`, `tts:
  avspeech`, `mode: cascade`; Piper → `tts: piper`, `voice:
  ru_RU-denis-medium` with a working preview (`preview: engine=piper
  ... samples=46056`); cloud → key validated live ("Key works"), `mode:
  direct`, `s2s_backend: api`, `tts`/`voice` preserved for switching
  back. After every Apply the pipeline restarted (stop → start in the
  log) and `config.yaml` matched; the original config was restored
  afterwards (`diff` identical).

## Created / changed files

* New: `native/App/Sources/VoiceWizardView.swift` (may be split into
  small subviews), pure helper in `native/Sources/S2STCore/` + tests in
  `native/Tests/S2STCoreTests/`; `plans/P04_01_voice_setup_wizard.md`.
* Changed: `native/App/Sources/S2STApp.swift`,
  `native/App/Sources/SettingsView.swift`,
  `native/App/Sources/MenuBarView.swift`,
  `native/App/Sources/OnboardingView.swift`,
  `native/App/Sources/AppState.swift`,
  `native/App/Resources/Localizable.xcstrings`,
  `plans/status_current.md`, `plans/0000_main.md` (if new decision),
  `docs/roadmap.md`.

## Tests

* `swift test`:
  * wizard-mode → config mapping: system voice sets
    `mode=cascade, tts=avspeech` and a `com.apple.*`/empty voice;
    Piper sets `mode=cascade, tts=piper` and keeps a matching Piper
    voice; cloud sets `mode=direct, s2s_backend=api` and leaves
    `engine.tts` untouched;
  * every resulting config passes `Config.validate()`;
  * `requiresPipelineRestart` is true when only `target.voice` changes;
  * cloud mode is rejected when consent is not given or no key is
    stored (pure gating/validation function in `S2STCore` — D24).
* Live: open the wizard from Settings, popover and first-run; check
  that every mode card shows its pluses/minuses and the cloud warning;
  switch system voice → Piper (download a voice, preview) → cloud
  (paste key, validate, apply) and back; check `config.yaml` after
  Apply; check a running pipeline restarts and speaks with the new
  mode; Cancel changes nothing; re-open shows the current mode.
* All 9 locales contain the new keys; `swift test` and
  `native/scripts/build_app.sh` succeed.

### Live check recorded 2026-12-30

Driven through AX on the installed app (`/Applications/S2STranslator.app`,
UI language uk, live config untouched — mtime unchanged after Cancel):

* Settings → General shows the "Now: …" line and the
  `Voice setup wizard…` button; the button opens the `voice-wizard`
  window at the intro step with the current mode (cloud direct).
* Step "Voice mode" renders all three cards with title, summary,
  pluses, minuses and the privacy line (cloud in red); Next is disabled
  for the cloud card until the consent checkbox is ticked.
* Configure steps render: system voice (picker, preview, best-voice
  line, settings deep link, refresh), Piper (installed-voice picker,
  preview, language filter, catalog with "Downloaded" checkmarks),
  cloud (key field, paste/save, Keychain status, validate, delete).
* Summary step shows the selection and the Apply button; Cancel closes
  the window and leaves `config.yaml` unchanged.
* Reopening starts at the intro step again with the current mode
  (found and fixed a SwiftUI `@State`-reuse bug via `wizardSession` id).

Apply check (same day, AX on the installed app, config backed up to
`/tmp/config.backup-p04-01.yaml` and restored identically after):

* System voice: preview pressed, Apply wrote `mode: cascade`,
  `tts: avspeech`, `voice: ''`; wizard closed; pipeline restarted.
* Piper: configure step pre-selected `ru_RU-denis-medium`, preview
  produced audio (`preview: engine=piper voice=ru_RU-denis-medium
  samples=46056`), Apply wrote `tts: piper`, `voice:
  ru_RU-denis-medium`; summary read "Cascade (local) · Piper ·
  ru_RU-denis-medium".
* Cloud: consent checkbox required (Next disabled without it), live key
  validation showed "Key works", Apply wrote `mode: direct`,
  `s2s_backend: api` and kept `tts: piper` + `voice:
  ru_RU-denis-medium`.
* Found and fixed: the wizard did not close after Apply when the app
  was not frontmost (`NSApp.keyWindow` was nil) — `closeWindow()` now
  uses `@Environment(\.dismissWindow)(id: "voice-wizard")`; re-verified
  that Apply closes the window.

Not clicked live: the menu-bar popover button (status item is in the
macOS 26 overflow, not reachable through AX) and the onboarding voice
step (needs a fresh onboarding run); both use the same `openWindow(id:
"voice-wizard")` call as the verified Settings button.

## Acceptance criteria

1. The wizard can be opened at any time from Settings, the menu-bar
   popover, and first-run onboarding.
2. It lists all three output modes with pluses and minuses; the cloud
   card states that it is the most convenient, requires an API key and
   is not anonymous — everything the app hears goes to Google's cloud —
   and requires explicit consent before Apply.
3. Each mode can be configured inside the wizard: system voice
   (selection/refresh/deep link), Piper (catalog, download with
   progress, preview), cloud (key page, paste, save to Keychain,
   validate, delete key).
4. Apply writes a validated config (`engine.mode`, `engine.tts`,
   `target.voice`) and restarts a running pipeline with the new mode;
   Cancel/close leaves the config unchanged; reopening shows the
   current mode.
5. All new UI strings exist in the 9 locales.
6. `swift test` passes and the live check of all three modes succeeds.

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`).

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_02 README voice modes](P04_02_readme_voice_modes.md)
* [P04_04 Fast first run](P04_04_fast_first_run.md)
