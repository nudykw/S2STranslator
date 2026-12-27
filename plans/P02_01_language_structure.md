# P02_01: Language and project structure decision

## Goal

Fix the language and structure of the native project before writing code.

## Inputs

* Decisions D8 (Swift preferred) and D11 (minimal user actions) in
  [`0000_main.md`](0000_main.md).
* [`docs/engines.md`](../docs/engines.md).
* P02_01 grill (3 rounds, 2026-12-26): all decisions accepted by the user.

## Implementation steps

1. ✅ Swift confirmed: Apple Translation framework,
   AVSpeechSynthesizer, ScreenCaptureKit/Core Audio Taps — Apple-only;
   UI — SwiftUI menu-bar. Rust is not needed: all native-stage engines
   are covered by Swift (FluidAudio, ONNX Runtime Swift, Apple
   Translation).
2. ✅ D8 confirmation and the new decision D11 recorded in
   [`0000_main.md`](0000_main.md).
3. ✅ Project structure: Swift Package `native/` (`S2STCore` +
   executable `s2st`), modules by pipeline stage (capture → VAD →
   STT → MT → TTS → mixer) + `Permissions`, `Models`/`Paths`, see
   [`native/README.md`](../native/README.md). The YAML config is carried
   over 1:1 (`Config.swift`, Yams) and the MVP interfaces
   (`AudioCapture`, `STT`, `Transcript`). The Xcode project (`.app`, no
   App Sandbox, signed + notarized) — in P02_06.

## Grill decisions (2026-12-26)

* **Capture:** Core Audio Taps primary (per-app, no driver) →
  ScreenCaptureKit (whole system) → BlackHole only as a last resort:
  instructions + a "check" button, never auto-install. Minimum macOS —
  14.2.
* **Translation:** Apple Translation primary; pair coverage — spike in
  P02_04. Python/Argos and local LLMs — not taken.
* **Voice:** Piper via ONNX Runtime Swift — primary (voices download
  from inside the app on first launch, auto-speed carried over from the
  MVP); AVSpeechSynthesizer — instant fallback until download.
* **Models:** nothing is bundled except code. First launch:
  greeting → permission cards (deep-link + "verified") → STT-model and
  default-pack download with progress → listen → language detection →
  offer to download the missing pack with one button. No internet:
  AVSpeech fallback, translation unavailable until download.
* **STT/VAD:** WhisperKit (D12; FluidAudio rejected — Parakeet/en only),
  `small` by default (multilingual detection); tiny/base/small/turbo
  selectable in Settings. Silero via ONNX Runtime Swift — same model
  and thresholds, `chunk_seconds` cap via forced flush.
* **Languages (D11; MVP untouched):** target "Auto" = system language if
  its packs are already downloaded and ≠ source; else `ru` if ≠ source;
  else `uk`. Manually — any language with both an MT pack and a voice.
  The system-language pack, if not downloaded, is offered via a button,
  not downloaded automatically. Manual source == target → identity.
  Default voice: the first Piper voice of the language (ru → denis-medium,
  uk → lada-medium); before download — AVSpeech.
* **Mixer/UI:** master + translation; `source` 0.0 by default, with a
  warning when > 0 ("the original already sounds from the app"). UI:
  menu-bar + popover only (status, phrase, translation, language, gains)
  + settings window + global pause/resume hotkey.
* **Config:** YAML in `~/Library/Application Support/S2STranslator/config.yaml`,
  the same schema as the MVP; the UI edits it; Import/Export.

## Files created

| File | Description | Status |
|---|---|---|
| [`native/`](../native/README.md) | Swift Package: S2STCore + CLI probe `s2st` | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Scaffold build | compilation | `swift build` — Build complete | ✅ |
| `swift test` | unit | 12 tests (config, language detection, resampler, WAV) | ✅ |

## Acceptance criteria

1. ✅ The language decision is recorded (Swift).
2. ✅ Project structure and decisions are fixed in `0000_main.md` and here.
3. ✅ The scaffold builds (`swift build`), tests are green.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P02_01: grill decisions, native project scaffold |

---

## Links

* [Phase 2 Overview](P02_phase_native.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
