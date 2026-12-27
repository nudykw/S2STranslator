# Phase 2: Native (Swift preferred)

## Goal

Menu-bar app without Python/Ollama: Core Audio Taps (primary) /
ScreenCaptureKit (fallback), WhisperKit `small` (D12), Apple Translation
framework, AVSpeechSynthesizer (D13). The MVP config is carried over 1:1
(the same YAML format). Works with minimal user actions (D11): nothing is
bundled, downloads and system changes happen from inside the app, via a
button with an explanation.

## Dependencies

Phase 1: pipeline proven working, latency measured.

## Result

```
[app] ──► ScreenCaptureKit capturesAudio / Core Audio Taps (per-app)
        └─► Whisper → Apple Translation → Piper/AVSpeech → mixer → speakers
```

## Subtasks

| Plan | Description | Status |
|---|---|---|
| [P02_01_language_structure](P02_01_language_structure.md) | Language and project structure decision | ✅ (`native/` scaffold) |
| [P02_02_capture](P02_02_capture.md) | Core Audio Taps + ScreenCaptureKit fallback / BlackHole guide | ✅ |
| [P02_03_stt](P02_03_stt.md) | WhisperKit, `small` by default (D12) | ✅ |
| [P02_04_translation](P02_04_translation.md) | Apple Translation framework | ✅ (download button — P02_06) |
| [P02_05_tts](P02_05_tts.md) | AVSpeechSynthesizer (D13) | ✅ |
| [P02_06_ui](P02_06_ui.md) | UI: app, languages, voice, mixer, 1:1 config | ✅ (model-download progress is a minor leftover) |
| [P02_07_acceptance](P02_07_acceptance.md) | Acceptance as in the MVP + without Python/Ollama | ✅ |

## Phase acceptance criteria

1. Same acceptance as Phase 1 (translation heard, language auto-detection,
   latency measured, no double sound).
2. Runs without Python and without Ollama.
3. YAML config compatible with `mvp/config.example.yaml`.

## Testing

| Test | Type | Description |
|---|---|---|
| Stage and end-to-end latency measurements | manual | P02_07 |
| Smoke: per-app capture (Core Audio Taps) | manual | P02_02 |

---

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Engines](../docs/engines.md)
* [Audio](../docs/audio.md)
