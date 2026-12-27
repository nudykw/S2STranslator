# P01_03: VAD + phrase segmentation

## Goal

Silero VAD: cut the 16 kHz mono stream into phrases by
`engine.chunk_seconds`, dropping silence/music (Whisper hallucinates on
them).

## Inputs

* `VAD` protocol in [`mvp/src/s2st/vad.py`](../mvp/src/s2st/vad.py).
* `engine.chunk_seconds` from the config (phrase window).

## Implementation steps

1. Choose the backend: **sherpa-onnx + Silero** (decision D10 in
   `0000_main.md`; `torch.hub` is broken on torch 2.16, official
   ONNX URLs are dead). ✅
2. Implement `SileroVAD.segment()`: threshold 0.5, min silence 0.25 s,
   min phrase 0.3 s; `chunk_seconds` — the phrase length cap. ✅
3. Verify on the WAV recorded in P01_02: 3 segments in 10 s, silence
   does not turn into "phrases". ✅
4. Tests: silence → `[]`, validation, missing model, segments and the
   cap on `smoke_capture.wav` (skip if the file is absent). ✅
   Trap: `detector.front.samples` is invalidated after `pop()` — copy
   the samples before `pop()`.

## Files changed

| File | Change | Status |
|---|---|---|
| [`mvp/src/s2st/vad.py`](../mvp/src/s2st/vad.py) | `SileroVAD` implementation | ✅ |
| [`mvp/pyproject.toml`](../mvp/pyproject.toml) | `vad` extra (sherpa-onnx>=2.0) | ✅ |
| `mvp/models/silero_vad.onnx` | Silero model (gitignored) | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Silence / validation | unit | Silence → `[]`, errors are clear | ✅ |
| WAV from P01_02 | integration | Segments found, `chunk_seconds` cap works | ✅ |

## Acceptance criteria

1. Phrases are emitted on pauses; silence does not reach STT. ✅
2. `chunk_seconds` from the config controls the phrase window. ✅
3. The backend decision is recorded (D10). ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P01_03: Silero VAD, phrase segmentation |

---

## Links

* [Phase 1 Overview](P01_phase_python_mvp.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
