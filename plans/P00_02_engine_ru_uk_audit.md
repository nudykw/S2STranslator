# P00_02: Checking engines on ru/uk

## Goal

For each stage (STT, translation, TTS), confirm support for the target
languages `ru`/`uk` and record the MVP and native-stage choices. An
engine without ru/uk cannot be primary (decision D1).

## Inputs

* [`docs/engines.md`](../docs/engines.md) — engine matrices.
* Piper voice catalog: `huggingface.co/rhasspy/piper-voices`.

## Implementation steps

1. STT: Whisper (ru/uk + auto-detection) ✅; Parakeet/Moonshine are
   English-only — excluded. ✅
2. Translation: Argos Translate (ru/uk pairs, offline) ✅; Apple
   Translation for the native stage. ✅
3. TTS: Piper — voices `ru/ru_RU/*`, `uk/uk_UA/*` confirmed; Kokoro has
   no ru/uk — excluded. ✅
4. Stage latency targets (1.5–3 s end-to-end) recorded. ✅

## Files created

| File | Description | Status |
|---|---|---|
| [`docs/engines.md`](../docs/engines.md) | Engine matrices and latencies | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Manual Piper catalog check | manual | ru/uk voices listed in `tts.py:PIPER_VOICES` | ✅ |

## Acceptance criteria

1. Every stage has a primary engine with confirmed ru/uk. ✅
2. Excluded engines are named with a reason. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| 1 | — | P00_02: engine audit on ru/uk |

---

## Links

* [Phase 0 Overview](P00_phase_research_skeleton.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
