# P00_03: Scaffold: config, interfaces, mixer

## Goal

MVP scaffold without engine implementations: config as the single
source of truth, engine protocols, pure mixer math, CLI `--check`.

## Inputs

* [`0000_main.md`](0000_main.md) — architecture and decisions D1–D8.
* [`mvp/config.example.yaml`](../mvp/config.example.yaml).

## Implementation steps

1. `config.py`: dataclasses + validation (`target ∈ {ru, uk}`, voice ↔
   language, gains [0, 1]). ✅
2. Protocols: `capture.py`, `vad.py`, `stt.py`, `mt.py`, `tts.py` —
   interfaces only. ✅
3. `mixer.py`: `master * (source*src + translation*tr)`, clipping
   [-1, 1]. ✅
4. `__main__.py`: `--check`, `--list-devices`, `--print-config` —
   without BlackHole and `sounddevice`. ✅
5. `pipeline.py`: scaffold, `run()` — `NotImplementedError` until
   Phase 1. ✅
6. Config and mixer tests (10 tests). ✅

## Files created

| File | Description | Status |
|---|---|---|
| [`mvp/src/s2st/config.py`](../mvp/src/s2st/config.py) | Config load and validation | ✅ |
| [`mvp/src/s2st/mixer.py`](../mvp/src/s2st/mixer.py) | Mixer math | ✅ |
| [`mvp/src/s2st/__main__.py`](../mvp/src/s2st/__main__.py) | CLI: `--check`, etc. | ✅ |
| [`mvp/src/s2st/{capture,vad,stt,mt,tts,pipeline}.py`](../mvp/src/s2st/) | Protocols and stubs | ✅ |
| [`mvp/tests/test_config.py`](../mvp/tests/test_config.py), [`test_mixer.py`](../mvp/tests/test_mixer.py) | Tests | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| `test_config.py` | unit | Validation, voice ↔ language, ranges | ✅ |
| `test_mixer.py` | unit | Formula, clipping, padding | ✅ |
| `--check` | smoke | config OK without BlackHole | ✅ |

## Acceptance criteria

1. `--check` works without BlackHole and without `sounddevice`. ✅
2. `pytest` green (10 passed). ✅
3. The pipeline depends only on protocols. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| 1 | — | P00_03: MVP scaffold, config, interfaces, mixer |

---

## Links

* [Phase 0 Overview](P00_phase_research_skeleton.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
