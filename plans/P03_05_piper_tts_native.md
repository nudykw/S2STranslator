# P03_05: Piper TTS in the native app (alternative voice engine)

> **Status: ✅ implemented and accepted live 2026-12-27.** The `CPiper`
> build (espeak-ng from Homebrew 1.52 + vendored ONNX Runtime 1.32),
> `Phonemizer`/`PiperTTS`, `engine.tts: avspeech|piper` in the config and
> settings, fallback to AVSpeech. The `denis-medium` voice is heard in
> the GUI (en→ru, latency ~2.2–2.6 s). `length_scale` auto-speed was
> verified empirically: the `scales` order `[noise_scale, length_scale,
> noise_w]` is correct, the direction is right (0.7→3.81 s, 1.0→4.86 s,
> 1.3→5.90 s), auto-speed really adapts (natural 4.86 s → 3.77 s for a
> 3.0 s target), but it is bounded by the [0.7, 1.4] clamp: the 2.05 s
> target (the VAD chunk cap) is unreachable for natural translation
> durations of 4–5 s, and lowering the floor to 0.5–0.6 gives only
> +11–19 % speed and errors in round-trip STT. "The voice does not
> auto-accelerate" is the chunk cap + clamp, not a bug. Identity when
> source == target is deliberate behavior (see the s2st-native skill).
> - **Fixed 2026-12-27 after live checking:** (1) `AsyncStream` →
>   `PhraseMailbox` (latest-only): processing lagged capture (latency
>   2.3–2.7 s vs the 2.05 s interval), the queue grew and drained for
>   15–23 s after silence; now the tail is ≤ 1 phrase (4–5 s).
>   (2) Auto-speed only accelerates: short phrases are no longer dragged
>   to chunk length (previously `first dur=1.80 → scale=1.139`), long
>   ones still compress to the 0.7 floor (verified: 3.01→0.700→2.34 s).
>   Startup 3–4 s is the WhisperKit `large-v3` load + the first phrase.
> Remaining (non-blocking): bundling espeak-ng/ORT into the `.app` for
> distribution, translating 8 keys to de/fr/es/pt/zh-Hans/ja
> (rate-limit 429).

## Goal

Bring Piper voice back (as in the Python MVP — better sounding than the
system AVSpeech compact) into the native app as an **additional**
engine: `engine.tts: avspeech | piper`, switching in Settings, fallback
to AVSpeech when a voice is not installed. Zero Python at runtime.

## Inputs

* Decision D13 (`0000_main.md`): native TTS = AVSpeechSynthesizer;
  Piper stays in the MVP and as a P03 candidate.
* Fact D14: sherpa-onnx v2.0.4 removed espeak-ng (PR #4055) — its
  SwiftPM does not fit; a custom phonemizer is needed.
* Python MVP (`mvp/src/s2st/tts.py`) — the working Piper reference:
  `piper_tts` 1.9.2, voices `mvp/voices/{ru_RU-denis-medium,uk_UA-lada-medium}.onnx`
  + `.onnx.json` (phoneme_id_map, sample_rate 22050, noise_scale, etc.),
  auto-speed `length_scale` (clamp 0.7–1.4, 10 % threshold, one re-synthesis).
* Facts from the wheel `piper_tts-1.9.2-cp39-abi3-macosx_11_0_arm64.whl`:
  - `espeakbridge.so` (507 KB) links only against `libSystem` → espeak-ng
    is statically compiled in; next to it `espeak-ng-data` — 19 MB
    (espeak dictionaries/voices for all languages, including ru/uk);
  - `espeakbridge.c` — a C wrapper (`initialize`, `set_voice`, `get_phonemes`);
  - `phonemize_espeak.py` — post-processing: `(lang)`-insertion filter,
    terminators, NFD decomposition, sentence splitting;
  - `phoneme_ids.py` — ids from `phoneme_id_map` in `*.onnx.json`
    (+ BOS/EOS/pad);
  - `voice.py` — ONNX inputs: `input` int64 `[1,n]`,
    `input_lengths` int64 `[1]`, `scales` float32
    `[noise_scale, length_scale, noise_w_scale]`, optionally `sid`;
    output — float32 PCM (22050 Hz); then resample to 16 kHz.
* `onnxruntime` (C API) — 1.32.0 is in the MVP venv (Python wrapper);
  for Swift the C API is needed (the official `onnxruntime-osx-universal2-*.tgz`
  release) or an xcframework. Do **not** use `onnxruntime-libs` from
  the sherpa-onnx package (the archive does not unpack in SwiftPM — D14).

## Key build decision (record before coding)

| Component | How we attach it | Why |
|---|---|---|
| espeak-ng | Build a static `xcframework` from the espeak-ng sources (CMake: `-DBUILD_SHARED_LIBS=OFF`) + our C wrapper target (after `espeakbridge.c`: `initialize`, `set_voice`, `get_phonemes`), `binaryTarget` | proven path: there are no quality SwiftPM packages for Piper; rebuilding espeak-ng is one-off |
| espeak-ng-data | Target resource (19 MB), the path passed to `initialize` | needed for ru/uk phonemization |
| onnxruntime | `binaryTarget` (C API, pinned version) | C API from the official release, no broken zips |
| Piper VITS | Our own Swift class via the ORT C API (3 inputs + opt. `sid`) | the model is plain VITS, reference — `voice.py` |
| Voices | `mvp/voices/*.onnx(.json)` → `AppPaths.voicesDir` (`~/Library/Application Support/S2STranslator/Voices`), plus future download from HF `rhasspy/piper-voices` | already downloaded and verified |

## Implementation steps

1. **espeak-ng xcframework**: build from sources (macOS arm64), verify
   `espeak_Initialize` + `espeak_TextToPhonemes` on ru/uk strings; C
   wrapper target after `espeakbridge.c`; the `espeak-ng-data` path —
   from Bundle/AppPaths.
2. **onnxruntime**: `binaryTarget` (or a local `Vendor/onnxruntime.xcframework`),
   verify linking and the `.app` size (expected +40–80 MB).
3. **Phonemizer (Swift)**: port `phonemize_espeak.py` + `phoneme_ids.py`:
   `text → phoneme ids` via `phoneme_id_map` from `.onnx.json`.
   Golden test: the id sequence matches the Python output
   (`piper_tts`) on 5–10 ru/uk phrases (save as fixtures).
4. **PiperVoice**: load `Voice ONNX + config`, inference via the ORT C
   API (`input`, `input_lengths`, `scales`), output →
   `MonoResampler` → 16 kHz mono.
5. **Auto-speed as in the MVP**: `target_duration` → recompute
   `length_scale` (clamp 0.7–1.4, re-synthesis when off by more than
   10 %); manual `tts_length_scale`.
6. **Engine in the pipeline**: `SpeechEngine` (protocol) =
   `AVSpeechTTS` | `PiperTTS`; `config.engine.tts`: `avspeech`
   (default) | `piper`; if no Piper voice for the language → fallback
   to AVSpeech + a warning event.
7. **UI**: Settings → General → "Voice engine" (AVSpeech / Piper) +
   Piper voice (ru — `ru_RU-denis-medium`, uk — `uk_UA-lada-medium`) /
   "Reveal the voices folder" button (import .onnx+.json).
8. **Measurements**: ru/uk synthesis latency (in the MVP Piper:
   ~0.06 s on a 1.5 s phrase), round-trip STT (text is recognized),
   comparison with AVSpeech.

## Files created/changed

| File | Description | Status |
|---|---|---|
| `native/Sources/CPiper/` | espeak-ng via Homebrew + C wrapper (espeak + ONNX Runtime inference) | ✅ |
| `native/Vendor/onnxruntime/` | ONNX Runtime 1.32 C API (fetched, not committed) | ✅ |
| `native/Sources/S2STCore/TTS/Phonemizer.swift` | espeak + phoneme_id_map | ✅ |
| `native/Sources/S2STCore/TTS/PiperTTS.swift` | VITS inference + auto-speed | ✅ |
| `native/Sources/S2STCore/Config.swift` | `engine.tts: avspeech\|piper` | ✅ |
| `native/Sources/S2STCore/Pipeline/Pipeline.swift` | TTS engine selection | ✅ |
| `native/App/Sources/SettingsView.swift` | Piper engine and voice UI | ✅ |
| `native/Tests/S2STCoreTests/PiperTests.swift` | synthesis tests | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Golden phoneme ids (ru/uk) | unit | Matches Python `piper_tts` | ✅ |
| ru + uk synthesis (Piper) | manual | Voice as in the MVP, `s2st say --engine piper` | ✅ |
| Round-trip STT | manual | Whisper recognizes ru/uk synthesis | ✅ |
| Auto-speed | unit/manual | target_duration → length_scale, clamp 0.7–1.4 | ✅ |
| AVSpeech fallback | unit | No voice → AVSpeech + warning | ✅ |
| `swift test` | unit | No regressions (30 tests) | ✅ |

## Acceptance criteria

1. The app's Settings switch the voice engine: AVSpeech / Piper.
2. Piper voices ru and uk from `AppPaths.voicesDir`; quality matches
   the MVP (user assessment), synthesis latency ≤ 0.3 s per phrase.
3. No Piper voice for a language → the app does not crash, falls back
   to AVSpeech.
4. No Python at runtime; `swift build`/`swift test` green; `.app`
   builds via `native/scripts/build_app.sh`.

## Risks

* Building espeak-ng for arm64/macOS (CMake + static linking) — the
  main risk; fallback path: build `libespeak-ng.a` once and put it as
  a local `xcframework`.
* The `.app` grows by ~60–90 MB (espeak-ng-data 19 MB + ORT).
* License: espeak-ng (GPLv3) / Piper (MIT — verify `piper1-gpl` — GPL!);
  fine for a local personal app, check before distribution.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P03_05: Piper TTS in the native app (additional engine) |

---

## Links

* [Phase 3 Overview](P03_phase_improvements.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [P02_05 TTS (AVSpeech)](P02_05_tts.md)
