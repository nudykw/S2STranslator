# MVP — Python

Python MVP: config, engine interfaces, mixer, tests. The pipeline is
implemented end-to-end (capture → VAD → STT → MT → TTS → mixer) and the
latency acceptance is done (see `../plans/P01_phase_python_mvp.md`).

## Quick start

```bash
cd mvp
python3.14 -m venv .venv
.venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
.venv/bin/python -m pytest -q
```

`--check` validates the config and reports what is missing from the
environment (sounddevice, BlackHole, piper, voices). Without BlackHole
and without sounddevice, `--check` still works and gives clear warnings
instead of crashing.

## Structure

```
src/s2st/
  __main__.py   CLI: --check, --list-devices, --print-config, --run
  config.py     YAML load + validation (target ∈ {ru, uk}, voice ↔ language)
  capture.py    PCM capture from BlackHole
  vad.py        VAD / phrase segmentation (Silero via sherpa-onnx)
  stt.py        Whisper (mlx-whisper / faster-whisper)
  mt.py         Argos / NLLB / Ollama
  tts.py        Piper, ru/uk voice catalog
  mixer.py      mixer math (implemented, test-covered)
  pipeline.py   pipeline assembly (3 threads + 2 queues)
tests/
  test_config.py test_mixer.py test_pipeline.py test_vad.py test_stt.py
  test_mt.py test_tts.py test_capture.py test_cli.py
scripts/
  download_voices.py   fetch Piper ru/uk voices (CC-BY-SA 4.0 — not shipped)
```

Rules: the pipeline depends only on the interfaces; the engine is chosen
by config `engine.*`; target languages are only `ru`/`uk`. See
`../AGENTS.md`.
