# AGENTS.md — S2STranslator

You are working in the **S2STranslator** project folder: real-time
translation of any app's audio on macOS into Russian/Ukrainian with a
spoken voice. First read this file, `plans/status_current.md` and
`plans/0000_main.md`, then the relevant skill from `.pi/skills/`.

## Current state

- **Phase 1 (Python MVP) and Phase 2 (native Swift app) are complete and
  accepted.** `mvp/` is a working end-to-end pipeline; `native/` is the
  menu-bar app installed at `/Applications/S2STranslator.app`.
  P03_05 (Piper TTS), P03_06 (in-app voice downloads), P03_07 (direct
  speech-to-speech, Gemini Live Translate, opt-in `engine.mode: direct`)
  and P03_08 (TinyASR alternative STT, `engine.stt: tinyasr`) are done
  and verified live; details in `plans/status_current.md` and
  `.pi/skills/s2st-native/SKILL.md`.
- **Phase 4 (product improvement) implemented 2026-12-30 (v0.3.0):**
  `plans/P04_phase_productization.md` — P04_01 voice setup wizard ✅,
  P04_02 README voice modes + cloud privacy ✅, P04_04 fast first run
  (TinyASR + system voice preset) ✅, P04_05 launch kit (demo video on
  YouTube, repo metadata, templates, launch drafts) ✅, P04_06 platform
  strategy ✅; P04_03 distribution without notarization: CI workflows,
  CHANGELOG, ad-hoc signing, 0.3.0 bump done — clean-Mac check pending.
  Decisions D19–D28 in `plans/0000_main.md`; details and live-check
  records in `plans/status_current.md`.
- Work strictly by the plans in `plans/` (same scheme as ai-gateway).
  Start with the first unfinished plan from `plans/status_current.md`
  (alphabetical order = execution order) and mark completed work
  (`✅` in steps, statuses in phase overviews). Do not skip stages
  without the user's explicit instruction.

## Immutable constraints

1. **Target languages.** The MVP restricts targets to `ru` and `uk` only
   (D1). The native app (D11, supersedes D1 there) uses dynamic targets:
   Auto = system language if its pack is installed and ≠ source, else
   `ru`, else `uk`; manual = any language with both an MT pack and a TTS
   voice. Any engine without ru/uk (e.g. Kokoro) is not a primary engine
   for the MVP. Full breakdown — `docs/engines.md`.
2. **Local-first:** no mandatory cloud API keys (Gemini, OpenAI…) in the
   MVP. Cloud is only an opt-in fallback, behind its own flag.
3. **Original muted by default** (`audio.mixer.source: 0.0`). If the
   source is not muted, the user hears double sound; that is a bug.
4. **BlackHole / permissions are the user's action.** Do not install
   drivers or change system audio settings without explicit confirmation.
   Code must work without BlackHole in `--check` mode and give a clear
   error if the device is absent.
5. **Engine interfaces must not be mixed with implementations.** The
   pipeline depends only on the protocols in
   `mvp/src/s2st/{capture,vad,stt,mt,tts}.py` (MVP) and
   `native/Sources/S2STCore/Protocols.swift` (native). A concrete engine
   is wired by config (`engine.*`), never hardcoded.
6. **Config is the single source of truth** for languages, voices and
   gains. Validation lives in `config.py` / `Config.swift`: gains in
   `[0, 1]`, voice must match the language.

## Environment

- macOS, Apple Silicon (arm64). Homebrew available, Python 3.14 via
  Homebrew.
- Project folder: `~/Projects/MacOS/S2STranslator`.
- MVP dependencies go in the venv inside `mvp/.venv` (not system Python).

## Commands

```bash
cd mvp
python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
.venv/bin/python -m pytest -q

cd native
./scripts/fetch_onnxruntime.sh  # once: ONNX Runtime bundle (Vendor/, gitignored)
./scripts/fetch_tinyasr.sh      # once: libtinyasr.a + TinyASR models (Vendor/, gitignored)
swift test
./scripts/build_app.sh          # xcodegen → xcodebuild → sign → /Applications
```

## Publishing rule (hard)

**Never `git push` or create a GitHub release without the user's
explicit confirmation.** Local commits and file changes are fine;
publishing is not. This applies to `gh repo create`, `git push`,
`git tag` for releases, and `gh release create`.

## Conventions

- **Code is English only** — file/function/variable names, comments,
  log and error strings. The only exceptions are UI localization
  resources (`Localizable.xcstrings`, `String(localized:)` /
  `LocalizedStringKey` keys) and test speech samples (ru/uk utterances).
- **Docs are English only**, except `README.uk.md` (the Ukrainian README,
  cross-linked with `README.md`, which is the GitHub default).
- After each change: run `--check` and the tests; mark steps done in the
  relevant plan `plans/P*.md`; record new decisions in the "Decisions"
  section of `plans/0000_main.md`.
- Do not delete/rename `mvp/config.example.yaml` or the interfaces
  without updating AGENTS/docs.

## Plans (structure as in ai-gateway)

- `plans/0000_main.md` — master architecture plan: architecture, stack,
  latency budget, decision log. `plans/status_current.md` — live status:
  verification snapshot, backlog, first unfinished task.
  `docs/roadmap.md` — phase roadmap. Drafts only in `plans/drafts/`;
  `plans/` holds only agreed plans.

### Naming convention

Hierarchical prefix: `P{phase}_{task}_{subtask}_description.md`

| Level | Format | Example | Meaning |
|---|---|---|---|
| Phase overview | `P{NN}_phase_*.md` | `P01_phase_python_mvp.md` | Phase overview |
| Task | `P{NN}_{TT}_*.md` | `P01_04_stt.md` | Phase 1, task 4 |
| Subtask | `P{NN}_{TT}_{SS}_*.md` | `P01_04_01_whisper_fallback.md` | Phase 1, task 4, subtask 1 |

- The phase number matches the `docs/roadmap.md` section; alphabetical
  file order equals execution order.
- Work strictly by the plans in `plans/`; the first one is the unfinished
  task from `plans/status_current.md`.

### Plan-writing rules

- Structure of each plan: **Goal → Inputs → Implementation steps →
  Created/changed files → Tests → Acceptance criteria → Git → Links**.
  Completed steps are marked `✅`; task statuses live in phase overviews
  and in `plans/status_current.md`.
- Each plan describes which tests will be added or changed.
- **Mandatory cross-links** (relative) in the "Links" section:
  `../README.md`, `0000_main.md`, `../docs/roadmap.md`; task plans also
  link their phase overview, subtasks also link their parent task.
- Plans are in English (project convention), one version, no duplicates
  with suffixes like `_ua`.
- New decisions go in the "Decisions" section of `plans/0000_main.md`,
  not into plans.

## Skills (read before working in an area)

- `.pi/skills/s2st-mvp/SKILL.md` — Python MVP implementation.
- `.pi/skills/s2st-audio/SKILL.md` — audio capture, BlackHole/ScreenCaptureKit/
  Core Audio Taps, mixer, gains.
- `.pi/skills/s2st-native/SKILL.md` — native stage (Swift), config and
  interface migration from the MVP.
