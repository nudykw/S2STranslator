---
name: s2st-mvp
description: "Implement the Python MVP of S2STranslator (real-time speech-to-speech translation on macOS, targets ru/uk only): BlackHole capture, VAD, Whisper STT, Argos MT, Piper TTS, mixer. Use when working in ~/Projects/MacOS/S2STranslator on mvp/, adding an engine implementation behind the existing protocols, or fixing latency/config issues. Always read AGENTS.md, plans/status_current.md and plans/P01_phase_python_mvp.md first."
---

# S2STranslator — Python MVP

## Before working

1. Read `AGENTS.md` and `plans/status_current.md` at the project root,
   find the first unfinished Phase 1 task (`plans/P01_*.md`).
2. Engines and languages — only from `docs/engines.md`. **Target
   languages: `ru`, `uk`.** Kokoro, Parakeet, Moonshine are forbidden as
   primary engines (no ru/uk).
3. Installing drivers (BlackHole) and switching the system output —
   only with the user's explicit confirmation.

## Architecture (do not break)

```
capture → VAD → STT → MT → TTS → mixer → output
```

- The pipeline depends only on the protocols in
  `mvp/src/s2st/{capture,vad,stt,mt,tts}.py`. An engine implementation
  = a new class behind a protocol, selected by config `engine.*`.
- Config is the single source of truth: languages, voice, gains, model.
  Validation — in `config.py` (target ∈ {ru, uk}, voice ↔ language,
  gains [0, 1]).
- Mixer: `master * (source*source_frame + translation*translation_frame)`,
  `source` defaults to 0.0. Pure math in `mixer.py` — test-covered.

## Implementation order (Phase 1, P01_01→P01_08)

1. **M1:** venv + `pip install -e . pytest`; `--check` green.
2. **M2:** `capture.py` — sounddevice, 16 kHz mono, device by name
   (`audio.capture_device`), smoke test: record 10 s → WAV.
3. **M3:** Silero VAD (torch or sherpa-onnx), phrase window from config.
4. **M4:** mlx-whisper (fallback faster-whisper), `source.language: auto`
   → Whisper `language=None`. Measure per-phrase time.
5. **M5:** Argos Translate; download ru/uk language pairs; Ollama
   fallback — only via the `engine.mt: ollama` flag.
6. **M6:** Piper: voice-download script from
   `huggingface.co/rhasspy/piper-voices` (ru: denis/dmitri/irina/natasha/
   ruslan; uk: lada/mykyta/oleksa/tetiana), playback queue, voice from
   config.
7. **M7:** CLI: start/stop, show config and state, gains from config.
8. **P01_08:** end-to-end measurements (target 1.5–3 s), record the
   result in `plans/status_current.md`.

## Check after each step

```bash
cd mvp
.venv/bin/python -m s2st --config config.example.yaml --check
.venv/bin/python -m pytest -q
```

Mark steps `✅` in the corresponding plan `plans/P01_*.md` and update
`plans/status_current.md`. New decisions go in the "Decisions" section
of `plans/0000_main.md`.

## Traps

- **No BlackHole → a clear error, not a crash.** `--check` must work
  without the device and without sounddevice installed.
- **Double sound** = `source > 0` or the original is re-emitted. By
  default `source: 0.0` — the original is dropped.
- **Whisper hallucinates on music/noise** — VAD and the short-phrase
  filter are mandatory (M3), not optional.
- **Argos pairs** are not all downloaded out of the box:
  `argos-translate --update-packages` and a pair check before launch
  (in `--check`).
- Do not pull cloud keys into the MVP. Do not hardcode languages/voices
  outside the config.
