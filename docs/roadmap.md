# S2STranslator — Roadmap

## Vision

S2STranslator is a native macOS (Apple Silicon) menu-bar app that takes the
audio of any app, translates it on-device and speaks the translation out
loud — without a virtual audio driver and without a mandatory cloud key:
**capture → VAD → STT → translation → voice → mixer**, local-first, with
**1.5–3 s** latency. Comparable tools do exist (see the comparison table in
the [README](../README.md#how-it-compares-december-2026)); the
differentiator is "simple native macOS", not "first of its kind".

## Phases

| Phase | Plan | Goal | Acceptance criterion |
|---|---|---|---|
| P00 | [Phase 0: Research + scaffold](../plans/P00_phase_research_skeleton.md) | Engines verified on ru/uk, scaffold with interfaces | ✅ done (2026-12-26) |
| P01 | [Phase 1: Python MVP](../plans/P01_phase_python_mvp.md) | End-to-end translation via BlackHole | English video → Piper voice translation heard; latency measured |
| P02 | [Phase 2: Native](../plans/P02_phase_native.md) | Swift menu-bar app without Python/Ollama | Same acceptance as P01, plus per-app capture |
| P03 | [Phase 3: Improvements](../plans/P03_phase_improvements.md) | On demand: per-app without BlackHole, voice cloning, files, subtitles, direct speech-to-speech (P03_07, additional, local-first) | — |
| P04 | [Phase 4: Product improvement](../plans/P04_phase_productization.md) | Voice setup wizard, README voice modes + cloud privacy, distribution without notarization, fast first run, launch kit, platform strategy, update check (2026-12-30) | 🔄 P04_01, P04_02, P04_04, P04_05, P04_06 done; P04_03 — v0.3.0 published, clean-Mac check pending |

Phase numbers match the plan prefixes in `plans/` (`P{NN}_…`): alphabetical
file order equals execution order.

**Platform strategy (P04_06, D22):** macOS 15+ / Apple Silicon only for now —
no Windows/Linux, no two-way meeting interpretation, file mode and subtitles
are on-demand plans (P03_03/P03_04). Reopening the platform question needs
the demand gate (≥ 300–500 GitHub stars **and** ≥ 5 independent
[platform requests](https://github.com/nudykw/S2STranslator/issues/new?template=platform_request.yml)
**and** an explicit decision): iOS/iPadOS in Swift comes first; a Rust engine
core behind platform shells only after the gate and a CPU latency spike — see
[`plans/P04_06_platform_strategy.md`](../plans/P04_06_platform_strategy.md).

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
