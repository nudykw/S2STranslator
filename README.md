# S2STranslator

🇺🇦 [Українська версія](README.uk.md)

Real-time speech-to-speech translation for macOS (Apple Silicon): the audio
of any app (YouTube, VLC, Zoom, a browser…) is captured, transcribed,
translated and spoken back — locally, with no cloud API keys.

```
capture → VAD → STT (Whisper) → translation → TTS → mixer → speakers
```

Measured end-to-end latency: **1.4–2.4 s** on Apple Silicon.

## Status

- **Phase 1 — Python MVP** (`mvp/`): ✅ complete. BlackHole capture, Silero VAD
  (sherpa-onnx), mlx-whisper STT, Argos Translate, Piper TTS. Target languages
  restricted to `ru` / `uk`.
- **Phase 2 — native Swift app** (`native/`): ✅ complete and accepted.
  Menu-bar app, Core Audio Taps / ScreenCaptureKit capture, WhisperKit STT,
  Apple Translation, AVSpeechSynthesizer + Piper TTS, String Catalog
  localization (9 locales). Target languages are dynamic: **Auto** picks the
  system language if its translation pack is installed (otherwise `ru`, then
  `uk`); manual selection offers any language with both a translation pack
  and a TTS voice.
- **Phase 3 — improvements** (`plans/P03_*`): Piper TTS as an alternative
  native engine ✅; more on demand.

## Quick start (native app)

```bash
cd native
./scripts/build_app.sh        # xcodegen → xcodebuild → sign → /Applications
```

Requires: macOS 15+, Apple Silicon, Xcode, `brew install espeak-ng`, and the
ONNX Runtime bundle fetched once via `native/scripts/fetch_onnxruntime.sh`
(MIT, not committed). On first launch, grant **Screen Recording & System
Audio** in System Settings (two lists on macOS 26) — the app guides you
through it. Models, translation packs and voices download from inside the
app; nothing is bundled except code.

## Quick start (Python MVP)

```bash
cd mvp
python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
```

## Structure

- `native/` — Swift package `S2STCore` (protocols, engines, pipeline) + the
  `s2st` CLI probe + the Xcode menu-bar app (`native/App/`, built with
  xcodegen). See `native/README.md`.
- `mvp/` — Python MVP: config, engine interfaces, mixer, tests. See
  `mvp/README.md`.
- `plans/` — phase/task plans (`P{NN}_{TT}_*.md`), the master architecture
  plan `0000_main.md`, and the live status `plans/status_current.md`.
  Roadmap: `docs/roadmap.md`.
- `docs/` — research and engine matrices: `research.md`, `engines.md`,
  `audio.md`.
- `tools/` — small Swift helpers (aggregate output device, volume control).
- `AGENTS.md` — instructions for AI agents working in this folder.

## Key decisions

- **Local-first:** no mandatory cloud keys or APIs. Apple Translation,
  WhisperKit and on-device voices only; cloud is an opt-in fallback in the
  MVP (Ollama).
- **Original muted by default** (`audio.mixer.source: 0.0`) — double sound
  is a bug, not a feature.
- **Engines behind protocols** in both implementations; engines are chosen
  by config (`engine.*`), never hardcoded.
- **Config is the single source of truth** — YAML, 1:1 compatible between
  MVP and native app (`~/Library/Application Support/S2STranslator/config.yaml`
  for the app).
- **No sandbox, ad-hoc signing** for now; a signed/notarized build is a
  later step.

## Licenses

This repository's own code is licensed under the **MIT License** (`LICENSE`).

Third-party components are listed in [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
One exception to note: the native Piper TTS engine links **espeak-ng**
(GPL-3.0-or-later) at build time, so a built `.app` containing it is
distributed under GPLv3 terms for that component (the same approach as the
upstream Piper project). Piper voice models are CC-BY-SA 4.0 and are **not**
included — download them yourself (see `mvp/scripts/download_voices.py`).
