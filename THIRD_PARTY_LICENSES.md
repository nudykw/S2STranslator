# Third-party licenses

The code in this repository is licensed under the **MIT License** (`LICENSE`).
The components below are not part of this repository's own code; they are
used as dependencies, system frameworks, or user-downloaded data. Their
licenses are permissive except where noted.

## Native (Swift)

| Component | Version | License | How it is used |
|---|---|---|---|
| [WhisperKit](https://github.com/argmaxinc/WhisperKit) | 1.2.0 | MIT | STT (CoreML Whisper models) — default engine |
| **TinyASR** (libtinyasr.a + en-ru-uk/tinylid/silero_vad packs) | 0.1.0 (repo 2026-12-28) | **GPL-3.0-or-later** | Optional STT engine (`engine.stt: tinyasr`); built/fetched by `native/scripts/fetch_tinyasr.sh`, models downloaded in-app; see note below |
| [Yams](https://github.com/jpsim/Yams) | 6.4.1 | MIT | YAML config load/dump |
| [FluidAudio](https://github.com/FluidInference/FluidAudio) | 0.9.1 | Apache-2.0 | Silero VAD (CoreML) |
| [swift-argument-parser](https://github.com/apple/swift-argument-parser) | 1.8.2 | Apache-2.0 | Transitive (WhisperKit) |
| [ONNX Runtime](https://github.com/microsoft/onnxruntime) | 1.32.0 | MIT | C API for Piper VITS inference; fetched by `native/scripts/fetch_onnxruntime.sh` (not committed) |
| **espeak-ng** | 1.52.0 (Homebrew) | **GPL-3.0-or-later** | Phonemization for Piper voices. See note below. |
| Apple frameworks (Core Audio, AVFoundation, Speech, Translation, ScreenCaptureKit, SwiftUI) | system | Apple system frameworks | Capture, output, STT/TTS/translation |

### Note on espeak-ng (GPL-3.0-or-later)

`espeak-ng` is the only copyleft component. This repository ships only
our own C wrapper (`native/Sources/CPiper/`) that calls the espeak-ng
API; the library itself is installed separately via Homebrew
(`brew install espeak-ng`) and linked dynamically at build time.

- **Source distribution** (this repository): MIT, as above.
- **Built binaries**: a `.app` built from these sources links
  `libespeak-ng`, so that binary is distributed under the terms of the
  GPLv3 for the espeak-ng component — the same approach as the upstream
  [Piper](https://github.com/rhasspy/piper) project, which bundles
  espeak-ng the same way. Do not redistribute a built `.app` under MIT
  alone; either ship the espeak-ng source/offer it under GPLv3, or
  link espeak-ng yourself when building.

## Python MVP

| Component | Version | License | How it is used |
|---|---|---|---|
| [PyYAML](https://github.com/yaml/pyyaml) | ≥6.0 | MIT | Config |
| [sounddevice](https://github.com/spatialaudio/python-sounddevice) | ≥0.4.6 | BSD-3-Clause | CoreAudio capture/playback |
| [numpy](https://github.com/numpy/numpy) | ≥2.0 | BSD-3-Clause | PCM math |
| [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) | ≥2.0 | Apache-2.0 | Silero VAD |
| [mlx-whisper](https://github.com/ml-explore/mlx-examples) | ≥0.4.1 | MIT | STT (Apple Silicon) |
| [faster-whisper](https://github.com/SYSTRAN/faster-whisper) | ≥1.0 | MIT | STT fallback (CPU) |
| [argostranslate](https://github.com/argosopentech/argostranslate) | ≥1.10 | MIT | Offline MT (ru/uk pairs) |
| [piper-tts](https://github.com/rhasspy/piper) | ≥1.2 | MIT | TTS binary + voice catalog tooling |
| [pytest](https://github.com/pytest-dev/pytest) | ≥8.0 | MIT | Tests |

The `piper-tts` package itself bundles a statically linked espeak-ng
(GPL-3.0-or-later) in its `espeakbridge` helper — the same situation as
above: the Python package is MIT, its espeak-ng component is GPLv3.

## Downloaded data (not included in this repository)

| Data | License | Notes |
|---|---|---|
| Piper voice models (`ru_RU-*`, `uk_UA-*`, …) | CC-BY-SA 4.0 | Downloaded by the user from `rhasspy/piper-voices` via `mvp/scripts/download_voices.py`; gitignored (`mvp/voices/`, `*.onnx*`) |
| WhisperKit / Whisper model weights | MIT (OpenAI Whisper) | Downloaded at runtime into `~/Library/Application Support/S2STranslator/Models/` |
| Silero VAD model (`silero_vad.onnx`) | MIT (sherpa-onnx releases) | gitignored (`mvp/models/`) |
| Apple Translation language packs | Apple system data | Downloaded by the user in System Settings |
| Argos Translate language packages | MIT | Downloaded at runtime by `argostranslate` |
| BlackHole virtual audio device | GPL-3.0 | Installed by the user (`brew install --cask blackhole-2ch`); MVP only — the native app prefers Core Audio Taps |

## Excluded on purpose

- **Kokoro** — no ru/uk support.
- **XTTS-v2** — CPML (non-commercial) license; Phase 3 only after a
  license review (see `plans/P03_02_voice_cloning.md`).
- **Edge-TTS** — cloud, breaks the local-first requirement.

### Note on TinyASR (GPL-3.0-or-later)

TinyASR (`github.com/dkaraush/tinyasr`, models `huggingface.co/TelegramMessenger/TinyASR`)
is GPL-3.0-or-later — both the library and the model files. It is an
*optional* engine: a build that includes it (`CTinyASR` + `Vendor/tinyasr`)
links `libtinyasr.a`, so that binary is distributed under the terms of
the GPLv3 for the TinyASR component (same approach as espeak-ng above).
The repository's own source stays MIT; headers in
`native/Sources/CTinyASR/include/` are copied from the upstream repo and
carry its GPL-3.0 header.
