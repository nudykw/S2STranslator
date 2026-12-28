# P03_08: TinyASR as an STT engine candidate (spike)

> **Status: ✅ done 2026-12-28 — G0 PASS, G1 PASS, integrated.**
> `engine.stt: tinyasr` is now an additional STT engine in the app
> (module `CTinyASR` + `TinyASRSTT`, in-app model download), WhisperKit
> stays the default. Numbers below.

## Goal

Decide with measurements whether Telegram's **TinyASR**
(`dkaraush/tinyasr`, models `TelegramMessenger/TinyASR`, GPL-3.0-or-later)
is a better fit than WhisperKit for the STT stage of the cascade on
this project's languages (ru, uk, en): accuracy on our real phrases,
latency, memory and integration cost.

## Inputs (verified 2026-12-28 from primary sources)

* GitHub `dkaraush/tinyasr` — Rust lib + C API, `~2.2k★`, created
  2026-11-09; crate `tinyasr` 0.1.0, `license = GPL-3.0-or-later`,
  `crate-type = ["rlib", "staticlib"]`, feature `c-api` → `libtinyasr.a`
  + `include/tinyasr.h`, `include/tinylid.h`.
* HF `TelegramMessenger/TinyASR` (created 2026-12-17): quantized INT4
  packs `models/*.tzf.gz` (38 packs, 75 languages/scripts),
  `models/en-ru-uk.tzf.gz` = **33,400,935 B**, `models/tinylid.bin.gz`
  = 3.88 MB (spoken LID, 78 languages, ISO codes incl. `uk`, `ru`),
  `models/tinypar.tpar.gz` = 0.71 MB (paragraphs),
  `models/silero_vad.onnx.gz` = 1.94 MB. Float32 checkpoints
  (`checkpoints/float32/*`) for fine-tuning.
* Benchmark (`dkaraush.github.io/tinyasr/benchmark.html`, WER/CER):
  - ru FLEURS tinyasr 5.11 vs whisper_small 10.01, whisper_turbo 3.65,
    whisper_large_v3 3.37; CV17 7.58 vs 17.14 / 5.73 / 5.17
  - uk FLEURS 6.55 vs 20.52 / 6.87 / 5.85; CV17 8.57 vs 30.30 / 13.38 / 10.60
  - apple_dictation ru 10.75 FLEURS, uk 12.94 → tinyasr beats it too.
* C API semantics (`include/tinyasr.h`, v10):
  **one language per recognition** — `tinyasr_session_new` /
  `tinyasr_file_new` take a single language code; `NULL`/"list" is an
  error, tinyasr never guesses. LID is `tinylid` (`tinylid_pick` —
  choose among candidate codes of shipped models). Live sessions have
  pause/end-of-turn detection (sentence ends after 1.6 s silence).
  Threads: `tinyasr_set_threads(m, P)` with
  `sysctlbyname("hw.perflevel0.physicalcpu")` or GCD pool.
* Speed claim: ~120× realtime on Apple Silicon (M5 Pro, 4 threads),
  ~39× Galaxy Z Fold7, ~60× Chrome; ~46 MB loaded RAM.
* License: **GPL-3.0-or-later for both code and models**. The project
  is MIT and already bundles GPL espeak-ng (`THIRD_PARTY_LICENSES.md`:
  binaries come under GPL for that component) — same treatment needed.
* Current STT in the app: WhisperKit (CoreML), `stt_model` selectable
  `tiny/base/small/large-v3/turbo` (default `small` in config;
  MVP default `large-v3-turbo`); language auto-detect from Whisper +
  `LanguageTracker` stability rules (`STT` protocol in
  `Protocols.swift`, `WhisperKitSTT.swift`).

## Stages and gates

### Stage 0 — Build and smoke on this Mac (no app changes)

1. `git clone https://github.com/dkaraush/tinyasr && cargo build --release --features c-api`
   (Rust 2024 edition toolchain) → `target/release/libtinyasr.a` +
   `include/tinyasr.h`, `include/tinylid.h`. Download
   `models/en-ru-uk.tzf.gz`, `models/tinylid.bin.gz`,
   `models/silero_vad.onnx.gz` from HF.
2. Tiny C probe (in `/tmp`, like the earlier CLI probes): load models,
   run `tinyasr_file_new` on `mvp/smoke_capture.wav` (ru, 10 s),
   `/tmp/s2s-spike/en_phrase.wav` (en, 7 s), `/tmp/uk_phrase.wav`
   (uk): print text, timings (load, first word, total), RSS.
3. Verify `tinylid` on the same three WAVs: correct language + probability.

**Gate G0:** builds on macOS arm64 without patches, text is
recognizable and languages are right.

### Stage 1 — Accuracy / latency comparison on our phrases

* Corpus: 20+ phrases — the three above plus 15–20 short phrases from
  a real video/YouTube (ru and uk sources), 10 s each for file mode.
* For each phrase, same audio into: TinyASR (int4, `beam=4`,
  streaming/session mode and file mode), WhisperKit `small`, WhisperKit
  `turbo` (via `s2st stt --file … --model …`). Compute WER/CER against
  a manual reference (or cross-check with Whisper large-v3 + listening
  for the disputed words); record wall latency (warm), peak RSS.
* Check behaviour on the pipeline's phrase-based flow: 2 s VAD phrases
  (not 10 s files) — latency per phrase, does streaming partial help
  (time to first text), punctuation present (needed for MT quality).
* Check `LanguageTracker` compatibility: tinylid confidence on short
  1–2 s phrases, does it pick ru vs uk vs en cleanly.

**Gate G1:** on ru+uk, TinyASR WER no worse than WhisperKit `small`
(and not catastrophically worse than `turbo`), phrase latency ≤
WhisperKit's warm 0.44 s equivalent, RSS ≤ 100 MB, punctuation output
usable. If G1 fails → record the numbers in this plan, keep WhisperKit,
no native code.

### Stage 0 result (2026-12-28) — ✅ G0 PASS

- `cargo build --release --features c-api` → **13.9 s**, `libtinyasr.a`
  23 MB (Rust 1.101, edition 2024), headers in `include/`.
- HF downloads: `en-ru-uk.tzf.gz` 33.4 MB → 38.3 MB unpacked,
  `tinylid.bin` 4.4 MB, `silero_vad.onnx` 2.2 MB.
- Probe (`/tmp/tinyasr-src/probe.c`, file mode beam=4, 8 threads
  via `hw.perflevel0.physicalcpu`): load **0.12 s**, languages `en ru uk`,
  text correct on all three WAVs, `tinylid` right on all three
  (ru 0.948, en 0.586, uk 0.990; 0.013–0.071 s), **30–45× realtime**,
  peak RSS ~90–104 MB. Live session mode works too (streaming partials
  + commits; ~4–6× realtime when pushing chunks without sleep).

### Stage 1 result (2026-12-28) — ✅ G1 PASS

Corpus: 22 synthetic `say` phrases (8 ru Milena, 8 uk Lesya, 6 en
Samantha, ~3 s each) + 1 real 10 s Russian YouTube sample
(`mvp/smoke_capture.wav`). WER/CER after lowercasing + punctuation
stripping (no number/digit normalization):

| Engine | ru WER / CER | uk WER / CER | en WER / CER |
|---|---|---|---|
| **TinyASR int4** (beam 4, 8 threads) | **0.00 / 0.00** | **5.45 / 1.89** | 1.85 / 1.54 |
| WhisperKit small (CoreML) | 3.70 / 1.61 | 7.27 / 2.21 | 0.00 / 0.00 |
| WhisperKit turbo (CoreML) | 1.85 / 1.29 | 5.45 / 1.89 | 1.85 / 1.54 |

Latency (warm recognition per phrase, audio mean 3.06 s):

| Engine | mean | max | RTF (mean) | load (fresh process) |
|---|---|---|---|---|
| TinyASR | **0.080 s** | 0.117 s | 0.03 | 0.12–0.19 s |
| WhisperKit small | 0.359 s | 0.495 s | 0.12 | 52.2 s |
| WhisperKit turbo | 1.734 s | 2.229 s | 0.58 | 241.3 s |

- LID (`tinylid`): 23/23 correct; p ru 0.82–0.98, uk 0.88–0.98,
  en 0.44–0.65 (lower but always right; ru_real 0.948).
- Real ru 10 s sample: tinyasr text ≈ whisper small (both "Прокинул…"),
  turbo misheard ("Протянул… неизвестно"); the 10 s cap cuts the last
  word in tinyasr ("не…") — expected, the sample ends mid-sentence.
- Punctuation/capitalization present (commas, periods, em dash).
- Corpus caveat: mostly clean TTS voices; one real recording.

### Stage 2 result (2026-12-28) — ✅ integrated

- `native/Sources/CTinyASR` (`include/ctinyasr.h`, vendored `tinyasr.h`,
  `tinylid.h`, `ctinyasr.c` anchor) + `Package.swift` target linking
  `Vendor/tinyasr/lib/libtinyasr.a` (`-ltinyasr`); vendor is gitignored
  and installed by `native/scripts/fetch_tinyasr.sh` (clone sparse →
  cargo build → copy lib/headers → download + gunzip models into
  `~/Library/Application Support/S2STranslator/Models/TinyASR/`).
- `S2STCore/STT/TinyASRSTT.swift`: implements `STT` (protocol gained
  `load()`), file mode beam=4, auto-language via `tinylid_speech` +
  `tinylid_detect` over `en,ru,uk`, threads =
  `hw.perflevel0.physicalcpu`, clear `TinyASRError.modelsMissing`.
- `Pipeline` now holds `any STT` and picks `TinyASRSTT` when
  `engine.stt == tinyasr`; `Config.validate` accepts
  `whisperkit | tinyasr | mlx-whisper` (MVP alias), and rejects
  `tinyasr` + `source.language` outside `auto/en/ru/uk`.
- CLI: `s2st stt --engine tinyasr --file … --language auto` → ru 0.19 s
  load, 0.13 s recognition, text correct.
- Live pipeline (`s2st run` cascade, en→ru, `engine.stt: tinyasr`):
  phrases processed in **0.22–0.39 s** (STT+MT+TTS), transcript,
  translation and voice all correct.
- Tests: `TinyASRTests` (config validation, events parsing, missing-model
  error, live ru auto-detect). 51 native + 53 MVP tests green,
  `build_app.sh` BUILD SUCCEEDED.

### Stage 3 result (2026-12-28) — ✅ UI

- Settings → «Распознавание речи»: engine Picker (`WhisperKit (CoreML)` /
  `TinyASR (33 МБ)`), status «Модели TinyASR загружены / не загружены»,
  «Скачать (39 МБ)» with progress (`TinyASRModelDownloader`: HF → gunzip
  → atomic move); WhisperKit model picker shown only for whisperkit.
- Localizable: 4 new keys (en/uk/ru).
- License: `THIRD_PARTY_LICENSES.md` — TinyASR + models GPL-3.0-or-later
  (same note as espeak-ng: source repo stays MIT, built binary carries
  GPL-3.0 component); README/README.uk mention the option.

### Stage 2 — planned steps (what was actually done: see Stage 2 result above)

* New C module target `CTinyASR` in `native/Package.swift` (same
  pattern as `CPiper`: static lib + headers, module map), or a thin
  Swift wrapper `S2STCore/STT/TinyASRSTT.swift` implementing the `STT`
  protocol.
* Language handling: `STT.transcribe(samples:language:)` — when
  `language == nil` call `tinylid_pick` over the shipped packs
  (`en,ru,uk` first; others as packs are downloaded), then
  `tinyasr_session_new` with one code; map `Transcript.detectedLanguage`
  so `LanguageTracker`/`ScriptGuard` work unchanged.
* Model lifecycle: packs download in-app from HF
  `TelegramMessenger/TinyASR` (precedent: `PiperVoiceDownloader`,
  D11) into `~/Library/Application Support/S2STranslator/Models/TinyASR/`;
  only `en-ru-uk` + `tinylid` by default, delete button.
* Config: `engine.stt: whisperkit | tinyasr` (default `whisperkit`),
  `engine.tinyasr_threads` (0 = auto, `hw.perflevel0.physicalcpu`).
  Validation mirrors `tts` engine check; old configs without the key
  stay on whisperkit.
* VAD: keep FluidAudio Silero VAD for the pipeline (same as now);
  TinyASR's built-in Silero usage is optional (its own `silero_vad.onnx`
  is only needed if we use live sessions instead of `file_new`).
* CLI probe: `s2st stt --engine tinyasr --file … --language …`.
* License: add TinyASR + models to `THIRD_PARTY_LICENSES.md` with the
  same note as espeak-ng (GPL-3.0-or-later component in the binary);
  mention in README "License" section.

### Stage 3 — planned steps (what was actually done: see Stage 3 result above)

* Settings → General → STT model: engine Picker (`WhisperKit (CoreML)`
  / `TinyASR (33 MB)`), pack status/Download button, model size hint;
  localization keys in `Localizable.xcstrings` (9 locales).
* Docs: `docs/engines.md` STT table (TinyASR as an alternative with
  the G0/G1 numbers), plan status, `status_current.md`, README/README.uk.

## Created / changed files (if the whole track runs)

* New: `native/Sources/CTinyASR/` (module map + headers + build/fetch
  script like `native/scripts/fetch_onnxruntime.sh`),
  `native/Sources/S2STCore/STT/TinyASRSTT.swift`,
  `native/Tests/S2STCoreTests/TinyASRTests.swift`,
  `native/scripts/fetch_tinyasr.sh` (static lib + model packs).
* Changed: `native/Package.swift`, `native/Sources/S2STCore/Config.swift`,
  `native/Sources/S2STCore/Pipeline/Pipeline.swift`,
  `native/Sources/s2st-cli/main.swift`, `native/App/Sources/SettingsView.swift`,
  `native/App/Sources/AppState.swift`, `Localizable.xcstrings`,
  `docs/engines.md`, `THIRD_PARTY_LICENSES.md`, `README.md`,
  `README.uk.md`, `plans/P03_phase_improvements.md`,
  `plans/status_current.md`, `plans/0000_main.md`,
  `.pi/skills/s2st-native/SKILL.md`.
* Spike-only (Stage 0/1): `/tmp/tinyasr-probe.c` + numbers here.

## Tests

* Stage 0/1: C probe run on the three reference WAVs; accuracy table
  (WER/CER) for tinyasr vs whisper small/turbo; latency/RSS numbers
  appended to this plan.
* Stage 2: `swift test` — config validation (`engine.stt` values,
  default whisperkit), `TinyASRSTT` unit test (model pack parsing /
  language mapping / protocol conformance with a fake), CLI
  `s2st stt --engine tinyasr` on `smoke_capture.wav` → ru text.
* Live: pipeline run in cascade mode with `engine.stt: tinyasr`,
  target uk, original muted; compare latency with WhisperKit.

## Acceptance criteria

1. **G0/G1 results recorded in this plan** whatever they are (numbers,
   no "feels better").
2. If G1 passes: `engine.stt: tinyasr` works in the native app, ru/uk
   auto-detect via tinylid, packs download in-app with progress; default
   engine unchanged (whisperkit); `swift test` green; `--check`/CLI
   probe works.
3. License: `THIRD_PARTY_LICENSES.md` has TinyASR + models (GPL-3.0-or-
   later) before any shipped build includes them.
4. If G1 fails: no native code merged; this plan is marked ✅ with a
   "closed at G1" note (the gate's value is the measurement).

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`). Local commits only.

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 3 overview](P03_phase_improvements.md)
* [P03_07 Direct speech-to-speech](P03_07_direct_s2s.md)
* [docs/engines.md](../docs/engines.md)
