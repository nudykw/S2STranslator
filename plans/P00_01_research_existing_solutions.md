# P00_01: Survey of existing solutions

## Goal

Understand what already exists for real-time translation of app audio on
macOS, and record what is missing — before choosing an architecture.

## Inputs

* [`docs/research.md`](../docs/research.md) — survey result.

## Implementation steps

1. Search via GitHub API + README: macOS-local solutions, dubbing with
   voice, research models. ✅
2. Compare: audio or text, local or cloud, platform, stars/license. ✅
3. Conclusion: there is no ready-made open-source "app audio → spoken
   translation" on macOS. ✅

## Files created

| File | Description | Status |
|---|---|---|
| [`docs/research.md`](../docs/research.md) | Solutions table and conclusion | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Manual survey | manual | Every candidate checked against README/code | ✅ |

## Acceptance criteria

1. The survey's main conclusion is recorded. ✅
2. The pipeline reference (Ferpajr, Windows) is named; Mac differences
   (BlackHole instead of WASAPI) are clear. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| 1 | — | P00_01: survey of existing solutions |

---

## Links

* [Phase 0 Overview](P00_phase_research_skeleton.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
