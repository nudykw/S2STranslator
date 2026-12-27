# P02_07: Phase 2 acceptance

## Goal

Accept the native stage by the same criteria as the MVP, plus running
without Python/Ollama.

## Inputs

* [`P02_phase_native.md`](P02_phase_native.md) — phase acceptance criteria.

## Implementation steps

1. ✅ End-to-end measurements (2026-12-26, `s2st run` + `s2st play`,
   English text of 4 sentences, 7.48 s):
   * phrase processing (VAD emit → STT → MT → TTS → mixer → output):
     **1.83 / 1.05 / 0.94 s** (first phrase cold — first AVSpeech `write`
     ≈0.7–1 s);
   * VAD tail (min_silence 0.25 s + 0.256 s window) ≈0.3–0.5 s;
   * total from end of speech to start of the voice ≈ **1.4–2.4 s**
     (target 1.5–3 s; MVP: 3 s).
   Stage breakdown (P02_03–P02_05 measurements): STT `small` 0.44 s/2 s,
   Apple Translation 0.09–0.18 s, warm AVSpeech ≈0.1 s (first ≈0.8 s),
   VAD 0.05 s model load / ~0 ms inference per window.
2. ✅ Check: `source: 0.0` by default, `MixerTests.sourceMuted`
   confirms the original does not reach the output (no double sound).
   **Found and fixed during acceptance:** the global tap captured its
   own output (the translation was recognized again) — now the tap
   excludes its own process via
   `stereoGlobalTapButExcludeProcesses` (`AudioApps.objectIDs(forPID:
   getpid())`); a repeat run gave exactly 3 original phrases with no
   self-capture.
   Language auto-detection: en and ru — through the pipeline; en/de/ru/uk
   — via `s2st stt` (all correct; stability rules — `LanguageTracker`).
3. ✅ Without Python/Ollama: the app's `otool -L` — system frameworks
   only (no python/ollama), `strings` contains no `ollama|python3`,
   no child processes; app is 11 MB, ad-hoc, macOS 15+.
4. ✅ Results recorded in [`status_current.md`](status_current.md).
5. ✅ Live GUI acceptance (2026-12-26, user): "Screen Recording &
   System Audio" permission granted (via `tccutil reset ScreenCapture
   local.s2st.translator` + the system sheet and toggle), onboarding
   passed, translation on a video is heard, hotkey ⌥⌘T works
   (pause/resume), translation/voice settings open from the app.
   Auto-following the system output verified: `output_device: default`
   + `AVAudioEngineConfigurationChange` → plugging in headphones
   switched the sound without restarting the app (2026-12-26).
   Found during acceptance and fixed: `AudioOutput` was not starting the
   engine (attach → device → connect → start order; check
   `engine.isRunning`); the global tap captured its own output (own PID
   excluded); auto-speed jumped (clamp 0.42–0.58, nonlinear correction
   with exponent 2.3, ±0.03 step per phrase); TCC entries are reset by
   rebuilding with an ad-hoc signature (fixed by `tccutil reset` +
   re-granting).

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| End-to-end measurement | manual | 1.83/1.05/0.94 s processing + ~0.4 s VAD = **1.4–2.4 s** | ✅ |
| Run without Python/Ollama | manual | `otool -L`/`strings`/child processes clean | ✅ |
| Global tap self-capture | manual | fixed (own PID excluded) | ✅ |
| Auto-detection en/de/ru/uk | manual | en/ru via pipeline, de/uk via `s2st stt` | ✅ |
| GUI acceptance (onboarding, hotkey, pack) | manual | all works (2026-12-26) | ✅ |

## Acceptance criteria

1. ✅ Same acceptance as Phase 1: translation heard (live GUI run),
   language auto-detection ✅, latency measured ✅ (1.4–2.4 s), no
   double sound ✅ (source 0.0).
2. ✅ Runs without Python and without Ollama.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P02_07: native stage acceptance |

---

## Links

* [Phase 2 Overview](P02_phase_native.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
