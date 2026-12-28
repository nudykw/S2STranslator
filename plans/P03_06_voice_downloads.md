# P03_06: In-app Piper voice downloads

> **Status: ✅ implemented and verified live 2026-12-28** — requested by the user
> after P03_05. Verified through the UI: the Languages tab shows the catalog list
> for the target language; `ru_RU-irina-medium` downloaded with progress
> (63 221 984 B + 6 142 B json) into `Voices`, got selected in
> `config.target.voice`, and the running pipeline synthesized/said a translation
> with it (autospeed log + `event spoke`). The test voice was then removed and
> `target.voice` restored to `ru_RU-denis-medium`. Before that Piper voices had
> to be placed into `~/Library/Application Support/S2STranslator/Voices` by hand.

## Goal

Let the user download Piper voices from inside the app: a catalog of the
voices published in `huggingface.co/rhasspy/piper-voices`, a download
button per voice for the current target language with progress, and the
new voice immediately available in the "Voice" picker (selected).

System (AVSpeech) voices cannot be downloaded by a third-party app — macOS
only downloads Enhanced/Premium voices through System Settings → Spoken
Content → Manage Voices; the Settings text already says so and offers the
deep link. So the download itself is a Piper feature.

## Inputs

* `mvp/scripts/download_voices.py` — the URL layout and the verified
  ru/uk catalog (`ru/ru_RU/<name>/<quality>/ru_RU-<name>-<quality>.onnx`).
* Decision D11 (`0000_main.md`): "nothing is bundled — the app downloads
  models, translation packs and voices from inside the app with an
  explanation and progress".
* Verified 2026-12-28 against the HF model API
  (https://huggingface.co/api/models/rhasspy/piper-voices → 3608 siblings):
  **193 `.onnx` voices across 60+ languages**, and the repo path can be
  derived from the voice id (`<locale>-<name>-<quality>` →
  `<lang>/<locale>/<name>/<quality>/<id>.onnx`; checked for all 193,
  0 mismatches). All 19 Apple Translation languages the app offers have
  at least one Piper voice. One id contains non-ASCII (`pt_PT-tugão-medium`)
  → the URL must be percent-encoded with `.urlPathAllowed`.

## Steps

- ✅ `S2STCore/TTS/PiperVoiceCatalog.swift`: 193 voice ids (embedded, from
  HF on 2026-12-28), `Voice(id:)` parsing, `repoPath`, `voices(for:)`,
  `voice(id:)`.
- ✅ `S2STCore/TTS/PiperVoiceDownloader.swift`: async download of
  `<id>.onnx` + `<id>.onnx.json` into `AppPaths.voicesDir` (skip existing,
  write via temp file + `replaceItemAt` so a partial file is never visible),
  progress 0…1 (`URLSession.download(from:delegate:)` +
  `URLSessionDownloadDelegate.didWriteData`), HTTP status check, clear
  `PiperVoiceDownloadError`.
- ✅ `AppState`: `voiceDownloadProgress: [String: Double]`,
  `piperCatalogVoices(for:)`, `downloadPiperVoice(_:)` (calls the downloader,
  `piperInstance.reloadVoices()`, bumps `voicesRevision`, selects the new
  voice in `config.target.voice`, reports failures via `errorMessage`).
- ✅ `SettingsView` (Голос Piper section): list of the catalog voices for
  the target language with a Download button / progress / "downloaded"
  checkmark; already-installed voices stay in the Pickers.
- ✅ **Language filter + preview (added 2026-12-28, user request)**: the catalog
  list has a `Язык голосов` Picker — default `.target` ("Как язык перевода (RU)",
  follows the translation language), any single language (from the 60+ in the
  catalog) or "Все языки (193)". `AppState.voiceCatalogFilter` /
  `voiceCatalogVoices` / `voiceCatalogLanguageCodes`; `isPiperVoiceInstalled`
  checks by voice, so the all-languages view is correct; a downloaded voice is
  auto-selected only when it belongs to the current target language.
  A `Прослушать голос` button (`AppState.previewSelectedVoice`) speaks
  `VoiceSample.text(for:)` (short phrase per Apple language, English fallback)
  with the selected voice (Piper `synthesize(voiceID:)` or `SpeechSynthesizerTTS`)
  and plays it through a dedicated `AudioOutput`; works for both engine branches
  and logs `preview: engine=… voice=… samples=…`. Verified live: piper preview
  produced 47 357 samples for `ru_RU-irina-medium`.
- ✅ Localization: new keys in `Localizable.xcstrings` for all 9 locales.
- ✅ Tests: `PiperVoiceCatalogTests` (id parsing, repo path, url encoding,
  per-language filtering) — offline; downloader is exercised live.
- ✅ Docs: `README.md`/`README.uk.md` bullet (voices download from inside
  the app), `plans/status_current.md`, `plans/P03_phase_improvements.md`,
  `0000_main.md` decision log, `s2st-native` skill.

## Files

* New: `native/Sources/S2STCore/TTS/PiperVoiceCatalog.swift`,
  `native/Sources/S2STCore/TTS/PiperVoiceDownloader.swift`,
  `native/Tests/S2STCoreTests/PiperVoiceCatalogTests.swift`,
  `plans/P03_06_voice_downloads.md`.
* Changed: `native/App/Sources/AppState.swift`,
  `native/App/Sources/SettingsView.swift`,
  `native/App/Resources/Localizable.xcstrings`, `README.md`,
  `README.uk.md`, `plans/P03_phase_improvements.md`,
  `plans/status_current.md`, `plans/0000_main.md`,
  `.pi/skills/s2st-native/SKILL.md`.

## Tests

* `swift test` — new `PiperVoiceCatalogTests`:
  - `ru_RU-denis-medium` parses to language `ru`, locale `ru_RU`,
    name `denis`, quality `medium`, repoPath
    `ru/ru_RU/denis/medium/ru_RU-denis-medium`;
  - `pt_PT-tugão-medium` → repoPath encodes to a valid URL
    (percent-encoded ã);
  - `voices(for: "ru")` = 5, `voices(for: "uk")` = 6, every
    `LanguageTracker`-relevant language of the app has ≥ 1 voice;
  - unknown id → nil; `dialect` voices (`en_GB…`, `en_US…`) all map to `en`.
* Live: download a voice through the Settings UI (progress, file appears,
  picker updates, `s2st say --engine piper` still works), and the pipeline
  speaks the translation with the new voice.

## Acceptance criteria

1. In **Settings → General → Voice → Piper**, under the voice picker, there
   is a list of the catalog voices for the target language that are not yet
   downloaded, each with a Download button; clicking it shows progress and
   finishes with the voice in the picker.
2. A finished download leaves exactly `<id>.onnx` + `<id>.onnx.json` in
   `~/Library/Application Support/S2STranslator/Voices` and the downloaded
   voice becomes `target.voice`.
3. Nothing is downloaded automatically; a failure shows `errorMessage` and
   no half-written `.onnx` remains in the Voices folder.
4. `swift test` passes (existing 30 + new catalog tests); the app builds;
   all 9 locales of `Localizable.xcstrings` have the new keys.

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`).

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 3 overview](P03_phase_improvements.md)
* [P03_05 Piper TTS](P03_05_piper_tts_native.md)
