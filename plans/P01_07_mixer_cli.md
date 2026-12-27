# P01_07: Mixer + CLI

## Goal

Assemble the whole pipeline: capture → VAD → STT → MT → TTS → mixer →
output; minimal CLI: start/stop, show current state.

## Inputs

* `Pipeline` in [`mvp/src/s2st/pipeline.py`](../mvp/src/s2st/pipeline.py).
* Mixer ready ([`mvp/src/s2st/mixer.py`](../mvp/src/s2st/mixer.py));
  gains come from the config `audio.mixer.*`.

## Implementation steps

1. `Pipeline.run()`: three threads (capture → VAD `feed()` → phrase
   queue; processing STT→MT→TTS→`mix()` → playback queue; output on
   `OutputStream`). Engines are built from the config, fakes can be
   injected. ✅
2. Missing BlackHole → a clear error in `open()`, not a crash. ✅
3. CLI: `--run` (stop — Ctrl+C), `--check`/`--print-config` — state.
   Gains only from the config, `source: 0.0` by default. ✅
4. Launch: `.venv/bin/python -m s2st --config config.example.yaml --run`. ✅
   Trap: `pop()` in `_drain` invalidates `front.samples` — copy before
   `pop()`; the playback sentinel must not be set before draining the
   processing queue (race, fixed by join ordering).

## Files changed

| File | Change | Status |
|---|---|---|
| [`mvp/src/s2st/pipeline.py`](../mvp/src/s2st/pipeline.py) | Main loop | ✅ |
| [`mvp/src/s2st/__main__.py`](../mvp/src/s2st/__main__.py) | `--run` flag | ✅ |
| [`mvp/src/s2st/vad.py`](../mvp/src/s2st/vad.py) | Streaming `feed()`/`flush()`/`reset()` | ✅ |
| [`mvp/src/s2st/capture.py`](../mvp/src/s2st/capture.py) | Output-device resolver | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Phrase flow on fakes | integration | Gains: source=0 → translation only; source=1 → mix | ✅ |
| `pytest -q` | unit | 41 passed | ✅ |
| Manual run on a local video | manual | Translation audible, original muted | ✅ (P01_08) |

## Acceptance criteria

1. The end-to-end loop works via the CLI. ✅ (code; live check — P01_08)
2. With `source: 0.0` the original is not heard (fake test). ✅
3. Without BlackHole — a clear error. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P01_07: pipeline + CLI start/stop |

---

## Links

* [Phase 1 Overview](P01_phase_python_mvp.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Audio](../docs/audio.md)
