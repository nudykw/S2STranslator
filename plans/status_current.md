# Current status

> **Last check: 2026-12-28** — Phase 1 (Python MVP) and Phase 2 (native
> stage) accepted; P03_05 (Piper TTS), P03_06 (in-app voice downloads),
> P03_07 (direct speech-to-speech, Gemini Live Translate) and P03_08
> (TinyASR STT) implemented and verified live.

## Verification snapshot (2026-12-28)

### Python MVP (Phase 1)

| Check | Command | Result |
|---|---|---|
| Environment | `mvp/.venv` (Python 3.14) | ✅ all extras, `requirements.lock` (85 packages) |
| Config/environment | `.venv/bin/python -m s2st --config config.example.yaml --check` | ✅ fully green (BlackHole, Silero, Whisper, Argos pairs, Piper voices) |
| Tests | `.venv/bin/python -m pytest -q` | ✅ **53 passed** |
| Live run | `python -m s2st --run` on YouTube | ✅ translation heard, pause **3 s**, "tail" **4 s** |

### Native stage (Phase 2)

| Check | Command | Result |
|---|---|---|
| Build | `native: swift build` | ✅ Build complete (`S2STCore` + `s2st`) |
| Tests | `native: swift test` | ✅ **54 passed** (config, `LanguageTracker`, resampler, WAV, translation, TTS, mixer, Piper, S2S, TinyASR) |
| MVP config | `s2st check-config mvp/config.example.yaml` | ✅ valid, values match |
| STT | `s2st stt --file mvp/smoke_capture.wav --model small` | ✅ language `ru`, text correct; 1.04 s on a 10 s file |
| STT latency | 2 s phrases, warm | ✅ **0.44 s** (`small`), en 0.56, de 0.54, uk 0.65; 1.0 s threshold not exceeded |
| Apple translation | `s2st translate --source en --target ru` | ✅ "The weather is nice today…" → «Сегодня хорошая погода…» (0.093–0.182 s) |
| Pairs/statuses | `s2st languages` | ✅ 19 base languages; en→ru, ru→en installed; de→ru — "pack not downloaded" (before any request) |
| Chunking | long text > 800 chars | ✅ 12 sentences → translated in 0.670 s |
| TTS (AVSpeech) | `s2st say --language ru/uk` | ✅ ru 2.89 s audio in 0.85 s; round-trip STT recognizes the text (ru, uk) |
| TTS auto-speed | `--target-duration 1.2` | ✅ 2.89 s → 1.58 s (rate clamp 0.65) |
| VAD (FluidAudio Silero) | `s2st vad --file mvp/smoke_capture.wav` | ✅ 5 phrases from 10 s, 2.0 s cap (D14) |
| Native pipeline | `s2st run --config …` on en.wav | ✅ en → VAD → WhisperKit → Apple Translate → AVSpeech: «Давай прогуляемся в парке.» (♪ 1.37 s) |
| App | `native/scripts/build_app.sh` | ✅ builds (11 MB, LSUIElement), signed with `S2ST Self-Signed` (TCC survives rebuilds), 9 `.lproj` |
| GUI acceptance | live run | ✅ translation on video, ⌥⌘T hotkey, auto-switch to headphones on system output change |
| Voice/packs | `resolveVoice`, `packStatuses`, `TranslationHostView` | ✅ code built; live system dialog — P02_07 |
| End-to-end latency | `s2st run` + `s2st play` | ✅ processing 1.83/1.05/0.94 s + VAD ≈0.4 s = **1.4–2.4 s** (target 1.5–3 s) |
| No Python/Ollama | `otool -L`, `strings`, child processes | ✅ clean |
| Global tap self-capture | repeat run | ✅ fixed: own PID excluded (previously the translation recognized itself) |
| Language detection | ru/en/de/uk | ✅ all correct |
| Capture (global tap) | `s2st capture --seconds 10` | ✅ 160000 samples, rms 0.037, peak 0.255, STT text correct |
| Per-app capture | `s2st capture --pid <pid>` | ✅ rms 0.037, text correct (`isExclusive=false`!) |
| ScreenCaptureKit capture | `--source sckit` | ✅ 3 s, STT text correct |
| App list | `s2st list-apps` + test player | ✅ playing process visible |
| No permission | `s2st capture ...` | ✅ clear error + deep-link, no crash |
| Piper TTS (native) | `s2st say --engine piper` | ✅ ru 3.20 s audio in 0.377 s (8.5× realtime), round-trip STT recognizes the text; `engine.tts: piper` in the app config |
| Piper auto-speed | `--target-duration 3.0` | ✅ natural 4.86 s → 3.77 s (clamp floor 0.7); only-accelerate, no slowdown branch |
| Pipeline tail | live run, stop the video | ✅ 23 s → 4–5 s (`PhraseMailbox`, latest-only) |
| Git | — | ✅ initialized 2026-12-27 for publication |

Known environment note: the system default output is the aggregate
`S2STrabslator Multi-Output`, and the AirPods are off → `afplay` fails
(-10875). The test player `s2st play --device "MacBook Pro Speakers"`
plays to an explicit device without changing system settings.

## Fixes

- **2026-12-29 — direct mode "silence" was not a bug** (diagnosed live):
  with `target: ru` and Russian input, Gemini Live Translate correctly
  returns digital silence (`first bytes [00 00 …]`, `inRms=0.0`) because
  `echoTargetLanguage: false` — input already in the target language is
  not parroted. A/B proof: same file, `target: uk` → real speech
  (channel ≈ −0.39). Debug RMS logging added to `GeminiLiveStream`
  (`inRms`/`rms`) and `Pipeline.onAudio` (every 20 chunks); new
  `MonoResamplerTests.pcmBuffer24k` and `KeychainTests` roundtrip.
  Keychain prompts: the app's designated requirement is stable
  (self-signed cert), so "Always Allow" sticks for it; the ad-hoc
  `s2st` CLI got a fresh cdhash per build — `scripts/sign_cli.sh`
  now signs it with the same identity so both share one requirement.
- **2026-12-29 — mode switch needed a manual restart** (reported live):
  `Pipeline.stop()` early-returned when `running == false`, i.e. while
  `start()` was still awaiting VAD/STT model loads, so a mode change
  mid-startup left a zombie pipeline running with the old config next
  to the new one. Fixed: `stop()` always records `stopRequested` and
  cleans up partial state; `start()` gates on it after every await and
  throws `PipelineError.cancelled`; `AppState` stores the start Task
  and cancels it in `stopPipeline()`, and ignores stale start results
  via a `pipeline === pipe` identity check. `swift test` 55 passed,
  app rebuilt (PID 64857).

## Backlog — agreed next steps

1. **P02_07 live GUI acceptance** — ✅ passed (permission granted,
   onboarding, translation on video, ⌥⌘T hotkey, translation/voice
   settings).
2. **P03_05_piper_tts_native** — ✅ implemented and accepted live
   2026-12-27 (Piper as an alternative engine, `engine.tts: piper`,
   denis-medium voice, auto-speed verified — clamp floor 0.7, see the
   plan). Remaining: dependency bundling for distribution.
3. **P03_06_voice_downloads** — ✅ implemented and verified 2026-12-28:
   Settings → Languages → "Голос Piper" lists the 193-voice catalog
   (huggingface.co/rhasspy/piper-voices) with a Download button, a
   language filter (`Язык голосов`: default = the translation language,
   any language, or "Все языки (193)") and a `Прослушать голос` preview
   button (Piper and system voices). A downloaded voice is selected
   automatically when it matches the target language. Live check:
   `ru_RU-irina-medium` (63 MB + json) downloaded with progress, preview
   synthesized 47 357 samples, spoken by the pipeline, then removed and
   `target.voice` restored. 35 tests pass (5 new).
4. **P03_07_direct_s2s** — ✅ done + live-verified 2026-12-28.
   Stage 0 ✅ G0 PASS; Stage 1 ❌ G1 FAIL (SeamlessM4T v2: MPS loops,
   CPU RTF 3.4×) → local track closed; Stage 3 ✅ Gemini Live
   Translate: `engine.mode: direct`, Keychain key + guided setup in
   Settings (Validate → «Ключ робочий»), `s2st s2s` probe, live
   check ru→uk 10 s phrase → 8.25 s speech, en→uk 7 s → 5.75 s,
   pipeline 2.5–3.0 s/phrase; direct mode switched to one continuous
   `GeminiLiveStream` session (no 2 s fragments). 54 native + 53 MVP tests green.
   Cascade stays the default.
5. **P03_08_tinyasr_stt** — ✅ done 2026-12-28. G0 PASS (builds in
   14 s), G1 PASS: WER ru 0.00% / uk 5.45% / en 1.85% (WhisperKit
   small 3.70/7.27/0.00, turbo 1.85/5.45/1.85), 0.080 s per phrase
   vs 0.36 s small / 1.73 s turbo, load 0.12 s vs 52–241 s, LID 23/23
   via tinylid. Integrated: `CTinyASR` + `TinyASRSTT`, `engine.stt:
   tinyasr` (default whisperkit), in-app model download, CLI
   `s2st stt --engine tinyasr`, Settings UI. GPL-3.0-or-later noted
   in THIRD_PARTY_LICENSES. 54 native + 53 MVP tests green.
6. Phase 3 (rest) — on demand: model download progress, enhanced
   voices, source-app selection, etc.

## Phase state

| Phase | Status |
|---|---|
| P00 — research + scaffold | ✅ done |
| P01 — Python MVP | ✅ done (P01_01–P01_08), accepted |
| P02 — native stage | ✅ accepted (P02_01–P02_07) |
| P03 — improvements | ⏳ on demand (P03_05 ✅, P03_06 ✅, P03_07 ✅, P03_08 ✅) |

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
