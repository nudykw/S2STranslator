# Phase 1: Python MVP

## Goal

End-to-end translation of app audio into `ru`/`uk` with a spoken voice:
BlackHole → VAD → Whisper → Argos → Piper → mixer → speakers.
Latency **1.5–3 s**, original muted by default.

## Dependencies

Phase 0: interfaces, config, decisions D1–D8.

## Result

```
BlackHole (16 kHz mono) → Silero VAD → mlx-whisper → Argos → Piper → mixer → speakers
```

## Subtasks

| Plan | Description | Status |
|---|---|---|
| [P01_01_environment](P01_01_environment.md) | venv, dependencies, `--check` green | ✅ |
| [P01_02_capture](P01_02_capture.md) | 16 kHz mono PCM stream from BlackHole | ✅ |
| [P01_03_vad_segmentation](P01_03_vad_segmentation.md) | Silero VAD, phrase segmentation | ✅ |
| [P01_04_stt](P01_04_stt.md) | mlx-whisper, language auto-detection | ✅ |
| [P01_05_translation](P01_05_translation.md) | Argos Translate, ru/uk pairs | ✅ |
| [P01_06_tts](P01_06_tts.md) | Piper, ru/uk voices, playback queue | ✅ |
| [P01_07_mixer_cli](P01_07_mixer_cli.md) | Mixer + CLI start/stop, state | ✅ |
| [P01_08_latency_acceptance](P01_08_latency_acceptance.md) | Latency measurements, acceptance | ✅ |

## Phase acceptance criteria

1. English video → Piper voice translation in Russian/Ukrainian is heard.
2. Source language auto-detection works for en/de/ru/uk.
3. `--check` and `pytest` are green.
4. Latency measured and recorded in `status_current.md`: 1.5–3 s budget
   met (3 s pause, 4 s tail after fixes).
5. No double sound with `source: 0.0`; the app does not crash without
   BlackHole (clear error).

## Testing

| Test | Type | Description |
|---|---|---|
| `tests/test_config.py`, `tests/test_mixer.py` | unit | config, mixer |
| Smoke: 10 s recording to WAV | manual | P01_02 |
| Stage and end-to-end latency measurements | manual | P01_04, P01_08 |

---

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Engines](../docs/engines.md)
* [Audio](../docs/audio.md)
