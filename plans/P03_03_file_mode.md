# P03_03: File mode

## Goal

Video-file translation with a lookahead buffer, without real-time capture.

## Inputs

* Phase 1/2 pipeline (VAD → STT → MT → TTS).

## Implementation steps

1. Input: audio/video file; lookahead buffer instead of live capture.
2. The same stage pipeline; output — voice + (optionally) subtitles.
3. Check on a local video; latency is not critical.

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| File translation | manual | Whole file translated, audio in sync | ⏳ |

## Acceptance criteria

1. A file is translated end-to-end without capture.
2. Translation sync with the original is acceptable.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P03_03: file mode |

---

## Links

* [Phase 3 Overview](P03_phase_improvements.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
