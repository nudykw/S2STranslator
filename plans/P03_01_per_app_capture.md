# P03_01: Per-app capture without BlackHole

## Goal

Capture only the selected app via Core Audio Taps, without the virtual
BlackHole device.

## Inputs

* [`docs/audio.md`](../docs/audio.md).
* Phase 2: Taps already available as a fallback (P02_02).

## Implementation steps

1. Make Core Audio Taps the primary path; BlackHole — fallback.
2. UI: source-app selection.
3. Check: other apps' audio is not captured.

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Per-app capture | manual | Only the selected app is captured | ⏳ |

## Acceptance criteria

1. Per-app capture works without BlackHole.
2. The system output is not switched.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P03_01: per-app capture without BlackHole |

---

## Links

* [Phase 3 Overview](P03_phase_improvements.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Audio](../docs/audio.md)
