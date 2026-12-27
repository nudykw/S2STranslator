# P01_02: Audio capture

## Goal

`capture.py` — a 16 kHz mono PCM stream from BlackHole, a level
indicator, and a smoke test "record 10 s to WAV and listen".

## Inputs

* `CaptureBackend` protocol in
  [`mvp/src/s2st/capture.py`](../mvp/src/s2st/capture.py).
* `audio.capture_device` from the config (substring, case-insensitive).

## Implementation steps

0. Install BlackHole (the user's action, via the shared terminal with
   sudo password input): `brew install --cask blackhole-2ch`; confirm
   the device is visible in `--list-devices`. Installation does not
   block the previous tasks, but is needed before the smoke test. ✅
   (installed 2026-12-26, visible in `--list-devices` after reboot; the
   `S2STrabslator Multi-Output` aggregate was created from the CLI — see
   `docs/audio.md`)
1. Implement `BlackHoleCapture`: `sounddevice.InputStream` at 16 kHz mono,
   device resolution by name; conversion to mono float32 @ 16 kHz at the
   capture boundary (not in the pipeline). ✅
2. `read(frames)` via `InputStream.read()`; `open()`/`close()` — stream
   start/stop. ✅
3. Missing device → a clear error (as in `--check`), not a raw CoreAudio
   exception. ✅
4. Level indicator (RMS/peak) for debugging and the CLI —
   `last_level()`. ✅
5. Smoke test: record 10 s to WAV, listen; record the result in
   `status_current.md`. ✅ (10 s, signal in every second: rms 0.03–0.05,
   peak ~0.2; sound confirmed by the user)

`FileCapture` is not introduced: BlackHole can be installed at any time,
and a file backend adds a second capture path to bypass a non-blocking
factor. File mode stays P03_03; WAV fixtures from the smoke test will
serve VAD/STT tests, and engines accept `np.ndarray` directly.

## Files changed

| File | Change | Status |
|---|---|---|
| [`mvp/src/s2st/capture.py`](../mvp/src/s2st/capture.py) | `BlackHoleCapture` implementation | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| BlackHole in `--list-devices` | manual | Device visible after installation | ✅ |
| Smoke: 10 s to WAV | manual | Capture audible, 16 kHz mono | ✅ |
| BlackHole absent | manual | Clear error, no crash | ✅ (unit tests in test_capture.py) |

## Acceptance criteria

1. `read()` returns mono float32 @ 16 kHz from BlackHole. ✅
2. Without BlackHole — a clear error. ✅
3. The WAV smoke test was listened to and confirmed. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P01_02: capture from BlackHole, 16 kHz mono |

---

## Links

* [Phase 1 Overview](P01_phase_python_mvp.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Audio](../docs/audio.md)
