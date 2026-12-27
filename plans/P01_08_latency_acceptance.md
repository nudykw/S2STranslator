# P01_08: Measurements and acceptance

## Goal

Measure end-to-end latency on real content and accept Phase 1 by the
criteria in the phase overview.

## Inputs

* [`P01_phase_python_mvp.md`](P01_phase_python_mvp.md) — acceptance criteria.
* [`docs/engines.md`](../docs/engines.md) — stage latency budget.

## Implementation steps

1. Stage measurements on real `smoke_capture.wav`: VAD 0.06 s on 10 s;
   STT warm **0.66 s** on a 1–3 s phrase; MT warm 0.12 s (en→ru);
   TTS 0.06 s per phrase (6× faster than real time). ✅
2. Live end-to-end test on YouTube: first version — pause **3–5 s**
   before the translation, translation "tail" after stopping the video —
   **10 s**. Bottleneck: not Whisper, but the phrase window — in
   streaming `feed()` the `chunk_seconds` cap was not applied, the
   segment waited for a pause in the speech. ✅
3. Fixes: forced phrase finalization when exceeding `chunk_seconds` in
   `feed()` (2.0 s cap); Piper auto-speed adapted to the source phrase
   duration (`tts_auto_speed`, clamp 0.7–1.4) — the Russian translation
   used to be longer than the English source. ✅
4. Repeat live test: pause **3 s** before the translation, "tail"
   **4 s**. The 1.5–3 s target is met at the boundary (worst case: 2.0
   window + ~0.9 processing). ✅
5. Check: translation is heard in the Piper voice; `source: 0.0` — the
   original is not re-captured (translation output goes directly to
   AirPods, not through the aggregate); without BlackHole — a clear
   error. ✅
   Known leftover: at startup there may be short phrase cuts (forced
   window cutting) — it normalizes after warm-up.

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| End-to-end measurement | manual | Pause 3 s, tail 4 s (live test) | ✅ |
| `--check` + `pytest` | smoke/unit | 44 passed, `--check` green | ✅ |

## Acceptance criteria

1. English video → Piper voice translation is heard. ✅
2. Language auto-detection: en and ru — live test; de — only via the
   MT pivot test (no live German STT test was run). Partially.
3. Latency measured and recorded: pause 3 s, tail 4 s. ✅
4. `--check` and `pytest` green. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P01_08: latency measurements, Phase 1 acceptance |

---

## Links

* [Phase 1 Overview](P01_phase_python_mvp.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
