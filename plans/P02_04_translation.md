# P02_04: Translation — Apple Translation framework

## Goal

Offline translation via the Apple Translation framework (Swift only).
Languages are dynamic (D11): target — "Auto" (system language if packs
are downloaded) or manually any language with an MT pack and a voice.

## Inputs

* [`docs/engines.md`](../docs/engines.md).

## Implementation steps

1. ✅ **Spike**: 47 locales / 19 base languages, pairs checked (see the
   "Spike" section below).
2. ✅ **Integrate the Apple Translation framework**: `AppleTranslator`
   (actor, `Translator`), `TextChunker`, `TranslationHostModel` /
   `TranslationHostView` (SwiftUI `.translationTask` — the pack-download
   path), `TranslationError` with clear texts. Platform raised to
   **macOS 15.0**. Fallback to Argos **rejected** by the P02_01 grill:
   a pair is unavailable → an honest UI error, no translation. Python /
   local LLMs are not taken.
3. ✅ **Translation latency measurement** (2026-12-26, `s2st translate`):
   ru→en 0.105 s; en→ru 0.093 s (short phrase), 0.182 s (the "The
   weather…" phrase); 12 sentences (~800+ characters, chunking) — 0.670 s.
   Spike: cold first call 0.577 s, warm 0.071 s. The warm ≤ 0.2 s target
   is met. `s2st languages`: en→ru and ru→en — installed; en→uk, de→ru,
   de→uk, ru→uk — supported, not downloaded (error "Translation pack
   de→ru not downloaded…", exit 1 — before any request). `s2st
   translate` (en→ru): "The weather is nice today…" → «Сегодня хорошая
   погода, давай прогуляемся в парке.»

## Pair coverage spike (2026-12-26, macOS 27.3, SDK 27.3)

* The framework is available from **macOS 15.0**; the public
  `TranslationSession(installedSource:target:)` — from **macOS 26.0**
  (`preferredStrategy` — 26.4). Our platform in `Package.swift` is 14.0,
  needs raising to 15.0.
* `LanguageAvailability().supportedLanguages` — **47 locales**
  (~24 languages, including `ru-Cyrl-RU`, `uk-Cyrl-UA`, en, de, fr, es,
  it, pl, ...).
* Checked pairs: `en→ru`, `en→uk`, `de→ru`, `de→uk`, `ru→uk`, `uk→ru`,
  `en→de`, `fr→ru`, `es→uk` — all `supported` (not installed);
  `ru→en` — `installed`.
* Latency of an installed pair (`ru→en`): **0.577 s** cold first call,
  **0.071 s** warm (phrase ~10 words).
* **Pack installation:** there is no public headless API for downloads
  (`canRequestDownloads`/`prepareTranslation` work for a session from
  SwiftUI `.translationTask`; the system shows its own download
  request). `TranslationSession(installedSource:target:)` works only
  for already installed pairs.

## P02_04 grill decisions (2026-12-26, all accepted by the user)

* **Minimum macOS — 15.0** (Translation framework; the machine is on 27.3).
* **Translation session:** SwiftUI-host `.translationTask` — the main
  path (the only one that can download packs); `installedSource:`
  (macOS 26+) — only the fast path for already installed pairs
  (CLI/tests).
* **Available languages list** = `supportedLanguages` ∩ "has a TTS
  voice" (D11), pair status (installed / needs download) in Settings.
* **Download UX:** only by button ("needed for translation, ~200 MB") →
  `prepareTranslation()` → system dialog; never download automatically.
* **identity:** `source == target` → no translation call, text as-is;
  empty text → the phrase is ignored.
* **Chunking:** text > 800 characters is split by sentences and joined.
* **Session cache:** one session per (source, target) pair, recreated
  on language change; warm target ≤ 0.2 s (fact: 0.071 s ru→en).
* **Errors:** `.unsupported` / needs download / error → the pipeline
  does not crash, the phrase is skipped, the UI shows a banner
  "download the en→ru pack". No Argos fallback.
* **Whisper codes → Locale.Language:** compare by base language code
  (`ru` == `ru-Cyrl-RU`); unsupported → an honest error.

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| en→ru, en→uk examples | manual | en→ru: meaningful translation ✅; en→uk: pack not downloaded → clear error ✅ | ✅ |
| Pair coverage spike | manual | 19 base languages, pair statuses | ✅ |
| `TranslationTests` (6) | unit | baseCode, chunking, identity, empty text, unsupported pair | ✅ |
| Warm latency ≤ 0.2 s | manual | 0.093–0.182 s (short), 0.67 s (long text) | ✅ |

## Acceptance criteria

1. ✅ Translation works offline for available (installed) pairs.
2. ✅ Missing pairs are detected before the first request
   (`LanguageAvailability.status` → `languagePackNotInstalled`).
3. ✅ Pack download by button (`TranslationHostView` +
   `prepareAndWait`) — connected in the P02_06 UI.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P02_04: translation via Apple Translation |

---

## Links

* [Phase 2 Overview](P02_phase_native.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Engines](../docs/engines.md)

## Known system problems (2026-12-27)

* **The Ukrainian pack crashes `translationd`**: translating into `uk`,
  the system daemon dies with `SIGABRT` in `EmbeddedAcousticRecognition:
  kaldi::ESNetworkPlan::LoadNetwork` (`KaldiErrorMessage`); afterwards
  `translationd` does not come back up (status `-6` in
  `launchctl print gui/501`) and even `en→ru` stops working. Fixed by
  rebooting/re-downloading the pack: remove Ukrainian in
  "Translation languages…" and add it again. Verified: `en→ru` (0.56 s)
  and `es→ru` work; `uk` on macOS 27.3 is a system model failure, not
  our code.
* **Whisper false detection** (Russian speech → `pt`) → error "pt→ru
  pack not downloaded"; closed by `ScriptGuard`.
* **`status(from:to:)` for identical languages** spams the framework
  error `pairing isn't supported: en_US-en_US` — now `src == tgt` is
  checked first.
* **`translationd` interruption** (XPC 4097 / Code 13) — `AppleTranslator`
  retries the request once.
* The system "Languages available for download…" sheet from
  `prepareTranslation()` may render with an empty list — workaround:
  System Settings → Language & Region → "Translation languages…" button.
