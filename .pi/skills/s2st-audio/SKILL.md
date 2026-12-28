---
name: s2st-audio
description: "macOS audio capture and routing for S2STranslator: BlackHole virtual device vs ScreenCaptureKit capturesAudio vs Core Audio Taps, system-output switching, permissions, and the 3-slider mixer (master/source/translation) with voice selection. Use when implementing or debugging capture, device selection, volumes, or \"original still audible\" problems in ~/Projects/MacOS/S2STranslator."
---

# S2STranslator — audio on macOS

## The main point

macOS **does not select an output device per app**. So capture is not
the same as "hearing only the translation": the original must either be
dropped or mixed with the translation deliberately. See `docs/audio.md`.

## Capture

| Method | When | Nuances |
|---|---|---|
| BlackHole | MVP | Virtual device, installed by the user (brew cask / pkg). The system output is switched to it by a script. Capture is read-only. |
| ScreenCaptureKit `capturesAudio` | native stage | No driver, **Screen Recording** permission. Screen audio, not per-app. |
| Core Audio Taps (14.4+) | native stage | Per-app capture, Screen Recording permission. Capture-only, cannot mute the source. |

- Never install drivers or switch the system output without the user's
  explicit confirmation. Without BlackHole the code must give a clear
  error (see `--check`).
- Capture format for STT: 16 kHz, mono, float32/int16 — convert at the
  `capture.py` boundary, not in the pipeline.

## Mixer

Config `audio.mixer.{master,source,translation}` ∈ [0, 1]:

```
out = master * (source_gain * source_frame + translation_gain * translation_frame)
```

- `source` defaults to **0.0** — the original is dropped. `> 0` means
  double sound (original + translation); warn the user in the UI/CLI.
- `master` is the last stage, after summing the channels; watch for
  clipping.
- The math is a pure function in `mvp/src/s2st/mixer.py` + tests. Do not
  drag audio/devices into it.

## Voice

`target.voice` — Piper voice id (`ru_RU-denis-medium`,
`uk_UA-tetiana-medium`). The voice prefix must match `target.language`
— checked in `config.py`, not in the UI. Native stage: Piper via ONNX
Runtime or AVSpeechSynthesizer (system ru_RU/uk_UA).

## Check

- `--list-devices` shows BlackHole (or a clear error).
- Smoke test: 10 s of capture → WAV → listen.
- `source: 0.0` → the original is not heard. `pytest` (mixer) green.
