# P03_04: Subtitle mode

## Goal

Translation text over a video without voice: STT → MT → subtitles.

## Inputs

* Phase 1/2 pipeline (VAD → STT → MT).

## Implementation steps

1. No-TTS mode: translation text only.
2. Subtitle overlay (native stage) or output to a `.srt` file.
3. Check on a local video.

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Subtitles on a video | manual | Text matches, timings correct | ⏳ |

## Acceptance criteria

1. Subtitles are generated without voice.
2. Timings match the speech.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P03_04: subtitle mode |

---

## Links

* [Phase 3 Overview](P03_phase_improvements.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
