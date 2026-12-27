# P03_02: Voice cloning (XTTS-v2)

## Goal

Voice cloning via XTTS-v2 — only after checking the CPML license
(non-commercial) and suitability on Apple Silicon (MPS).

## Inputs

* [`docs/engines.md`](../docs/engines.md) — XTTS-v2: ru/uk ✅, heavy.

## Implementation steps

1. Check the CPML license and usage requirements; record the
   conclusion. If the non-commercial restriction is unacceptable — the
   plan is closed.
2. Assess speed on Apple Silicon (MPS); compare with Piper.
3. If positive: integrate behind the `TTSEngine` protocol.

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Synthesis with a cloned voice | manual | Voice recognizable, ru/uk | ⏳ |

## Acceptance criteria

1. The license is checked and recorded.
2. Synthesis with a cloned voice works on ru/uk (if the license is OK).

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P03_02: XTTS-v2 voice cloning |

---

## Links

* [Phase 3 Overview](P03_phase_improvements.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Engines](../docs/engines.md)
