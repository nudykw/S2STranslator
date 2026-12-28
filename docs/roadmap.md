# S2STranslator — Roadmap

## Vision

On macOS (Apple Silicon) there is no ready-made open-source tool that takes
the audio of any app and speaks a translation in Russian or Ukrainian.
There are subtitles and cloud dubbing (Gemini). S2STranslator builds
exactly this assembly: **capture → VAD → Whisper → Argos → Piper → mixer**,
local-first, no mandatory cloud keys, with **1.5–3 s** latency.

## Phases

| Phase | Plan | Goal | Acceptance criterion |
|---|---|---|---|
| P00 | [Phase 0: Research + scaffold](../plans/P00_phase_research_skeleton.md) | Engines verified on ru/uk, scaffold with interfaces | ✅ done (2026-12-26) |
| P01 | [Phase 1: Python MVP](../plans/P01_phase_python_mvp.md) | End-to-end translation via BlackHole | English video → Piper voice translation heard; latency measured |
| P02 | [Phase 2: Native](../plans/P02_phase_native.md) | Swift menu-bar app without Python/Ollama | Same acceptance as P01, plus per-app capture |
| P03 | [Phase 3: Improvements](../plans/P03_phase_improvements.md) | On demand: per-app without BlackHole, voice cloning, files, subtitles, direct speech-to-speech (P03_07, additional, local-first) | — |

Phase numbers match the plan prefixes in `plans/` (`P{NN}_…`): alphabetical
file order equals execution order.

## Out of scope for the MVP

- Direct speech-to-speech models (SeamlessM4T, Qwen2.5-Omni) — research
  frontier, CUDA/cloud. Exception: P03_07 adds it as an *additional*
  Phase 3 capability, local-first with gates G0/G1; the MVP stays
  cascade-only.
- Cloud providers as a mandatory path (Gemini, Edge-TTS, OpenAI) — opt-in
  fallback flag only.
- Target languages other than `ru`/`uk` — forbidden by decision D1.
- Per-app selection of the **output** device — macOS cannot do it; solved
  by routing through BlackHole.

## Links

* [Architecture plan](../plans/0000_main.md)
* [Current status](../plans/status_current.md)
* [README](../README.md)
* [Engines](engines.md)
* [Audio](audio.md)
* [Research](research.md)
