# P03_07: Direct speech-to-speech (additional capability)

> **Status: ✅ done 2026-12-28 — Stage 0 ✅ (G0 PASS), Stage 1 ❌ (G1
> FAIL, local track closed), Stage 3 ✅ implemented + live-verified
> through the Gemini Live Translate API (see "Stage 3 result" below).**
> Requested by the user
> as an *additional* capability, not a replacement for the cascade.
> Priority order: **fully local first** (open weights, no account, no
> key); a cloud API is only a fallback, and then the app must make
> registration as easy as possible (guided key setup, Keychain storage).
> The cascade (`WhisperKit → Apple Translation → Piper/AVSpeech`) stays
> the default and is not changed by this plan.

## Goal

Add direct speech-to-speech translation (S2ST) as an opt-in engine
mode: a phrase of audio goes in, translated speech comes out, with no
intermediate text produced or shown by the pipeline. Capture, VAD,
mixer and the latest-only mailbox stay exactly as they are; only the
"translate" middle is replaced by a single `SpeechToSpeech` engine.

What "direct" means here, precisely: the model maps speech to speech
through an internal representation (discrete speech units / codec
tokens, as in SeamlessM4T, or audio tokens in an omni talker, as in
Qwen2.5-Omni). There is no explicit text stage the user can see or
correct — that is the trade-off this plan measures, not a detail.

## Inputs

* `plans/0000_main.md` — cascade architecture, latency target
  1.5–3 s, decisions D1 (MVP: ru/uk only), D11 (native: nothing
  bundled, models/packs download from inside the app with an
  explanation and progress), D15 (in-app downloads precedent:
  `PiperVoiceDownloader`).
* `docs/research.md` — SeamlessM4T/SeamlessStreaming and Qwen2.5-Omni
  recorded as "PyTorch/CUDA, not packaged for Mac. Not MVP."
* `native/Sources/S2STCore/Protocols.swift` — the boundary rule:
  pipeline depends only on protocols; implementations are wired by
  config. `Pipeline.swift:process()` — current cascade branch
  (STT → translate → synthesize → output) to branch on
  `engine.mode`.
* `native/Sources/S2STCore/Config.swift` — `Engine` struct
  (`stt`/`mt`/`tts`/`chunk_seconds`/…), validation in `validate()`.
  New config must be backward compatible: configs without the new
  keys default to the cascade.
* `mvp/` — Python MVP with MPS/PyTorch available; the only place a
  PyTorch S2ST model can be iterated on before any native port is
  decided (native acceptance: no Python/Ollama).
* `docs/engines.md` — ru/uk hard constraint table; D1 applies to the
  MVP, D11 dynamic targets to the native stage (any language with a
  pack + voice) — a direct engine must report its own supported
  pairs, not inherit the cascade's.

## Stages and gates

### Stage 0 — Candidate audit (no code)

For each candidate, verify from primary sources (model card, repo,
license file — not from memory), and record the result in a table
appended to `docs/research.md`:

| Question | SeamlessM4T v2 / SeamlessStreaming | Qwen2.5-Omni / Qwen3-Omni | Cloud realtime (fallback only) |
|---|---|---|---|
| S2ST pairs `X → ru`, `X → uk` (not ASR/T2T coverage) | ? | ? | ? |
| Runtime on Apple Silicon (MPS / MLX / CoreML / ONNX export) | ? | ? | WebSocket client in Swift |
| Size / memory footprint | ? | ? | n/a (server) |
| Streaming (phrase) latency vs offline | ? | ? | ? |
| License (commercial use allowed?) | ? | ? | ToS / data retention |
| Voice behaviour (expressive preservation vs fixed target voice) | ? | ? | ? |
| Signup: steps, card required for trial/free tier | n/a | n/a | ? (registration-ease score) |

**Gate G0:** at least one local candidate with verified `→ uk`
S2ST pairs → proceed to Stage 1. If none has `→ uk`, the local track
closes (document why), skip to Stage 3 (API only) — do not ship a
local mode that only speaks Russian.

### Stage 0 result (2026-12-28) — ✅ G0 PASS, local track open

Full audit table in [`docs/research.md`](../docs/research.md). In
short: **SeamlessM4T v2** and **SeamlessStreaming** both have
verified `→ uk` (and `→ ru`) S2ST pairs and are the local candidates;
**Qwen2.5-Omni-7B** `→ uk` is undocumented in card/paper/blog
(reserve only, hands-on proof required); **Qwen3-Omni-30B** has no
Ukrainian in speech input or output and is 70.5 GB — excluded. Both
local candidates are **CC-BY-NC-4.0**; the open question is whether
fairseq2 runs usefully on MPS (prebuilt wheels exist for Apple
silicon, no MLX/CoreML port). Cloud fallback pre-selected:
**Gemini Live Translate** (`ru`/`uk` verified, Native Audio free
tier, key via `aistudio.google.com/apikey`).

**Stage 1 spike order:** SeamlessM4T v2 first via the `m4t_predict`
CLI (proves MPS viability with the simplest install), then
SeamlessStreaming if the streaming stack is needed for latency.

### Stage 1 — Local spike in the Python MVP

* Add a `SpeechToSpeech` protocol stub to `mvp/src/s2st/` mirroring
  the existing ones, plus one implementation for the G0 winner
  (Seamless family, spike order in Stage 0 result above), driven by
  `engine.mode`/`engine.s2s_backend` in `mvp/config.example.yaml`
  (default: cascade).
* Spike on phrase files (no live capture yet): reuse
  `mvp/smoke_capture.wav` plus a small corpus of 20+ phrases
  (en/de/ru → ru/uk; proper names, numbers, code-switching).
* Measure, warm: end-to-end latency per phrase, memory, and
  recognizability of the output via round-trip Whisper STT on the
  synthesized speech. Compare side by side with the cascade on the
  same corpus.
* Also record: does the model need an explicit target-language hint?
  Does it detect the source language, or is `source.language` config
  required? (This decides `LanguageTracker` handling in Stage 2.)

**Gate G1 (local, native viability):** warm phrase latency ≤ 4 s
and round-trip recognizability no more than 10 % below the cascade
on the corpus. If the spike passes on MPS but no MLX/CoreML/ONNX
export path exists → local S2S stays a Python-MVP experiment; the
native app gets the API fallback only (Stage 3). If G1 fails →
close the local track, Stage 3 only. Either way the spike code stays
in `mvp/`; nothing is deleted.

### Stage 1 result (2026-12-28) — ❌ G1 FAIL, local track closed

Environment: spike venv (Python 3.11, torch 2.2.2 + fairseq2 0.2.1 +
`seamless_communication` 1.0.0 — the only combination that installs;
Python 3.14 has no fairseq2 wheels, `seamless_communication` pins
fairseq2 0.2.1/torch 2.2.2, `torchaudio` must be pinned to 2.2.2).
Checkpoint `seamlessM4T_v2_large.pt` (9.07 GB) + `vocoder_v2.pt`
(168 MB) cached in `~/.cache/fairseq2` (aria2, direct download —
`m4t_predict` itself is single-threaded and would take ~1.5 h).
Inputs: `mvp/smoke_capture.wav` (10 s real Russian speech) and a
7 s macOS `say` English phrase. Quality checked by round-trip
Whisper (`mlx-community/whisper-large-v3-turbo`).

| Run | Result |
|---|---|
| CPU float32 (CLI `m4t_predict`) | ✅ Correct: "Прокинув таку думку, що ось раніше були великі держави…" — but **34.4 s for 10 s input (RTF 3.4×)**, fails the 4 s gate |
| MPS float32 (wrapper, `SeamlessM4T`) | ❌ Degenerate loop: "Так, так, так…" / "Я знаю, я знаю…" (latency itself was fine: steady-state **1.6–2.0 s**) |
| MPS float16 | ❌ Empty output |
| MPS float32 + `NGramRepeatBlockProcessor(4)` + filtering | ❌ Still degenerate |
| torch 2.9.1 + fairseq2 0.8.1 (newer stack) | ❌ `seamless_communication` 1.0.0 does not import (`FileAssetMetadataProvider` removed) — a port, not a spike |

**Verdict:** SeamlessM4T v2 is numerically broken on MPS in its
supported stack, and too slow on CPU. Per the gate, the **local
track is closed**; `mvp/src/s2st/s2s.py` + `engine.mode`/`s2s_backend`
config stay as the protocol-level scaffold (53 MVP tests green),
but no local S2S engine ships. Next: **Stage 3 (Gemini Live
Translate API)**. SeamlessStreaming was not attempted — it shares
the same fairseq2 0.2.1 stack, so the MPS numerics risk is the
same, plus SimulEval complexity.

### Stage 2 — Native integration of the local engine (only if G1 passes)

* New protocol `SpeechToSpeech` in `Protocols.swift`:
  `func translate(samples: [Float], source: String?, target: String)
  async throws -> Speech` (mono 16 kHz in, 16 kHz out, like the
  capture contract; resample on the boundary if the model wants
  24 kHz).
* `Pipeline.process()`: branch on `engine.mode` — `.direct` skips
  STT/MT/TTS, emits no `.transcript`/`.translation` events (UI shows
  a "direct, no transcript" state), identity rule preserved
  (`target == source` → skip, original already audible).
* Config: `engine.mode: cascade | direct` (default `cascade`),
  `engine.s2s_backend: local | api` (default `local`), local model
  id. Validation: `direct + local` requires the model downloaded
  (mirrors the "pack not downloaded" normal state); `direct + api`
  requires a Keychain key (Stage 3).
* Model lifecycle: download in-app with progress (D11, same pattern
  as `PiperVoiceDownloader`), into
  `~/Library/Application Support/S2STranslator/Models/S2S/`, with a
  delete button. When direct mode is active, do not keep the
  cascade models resident (WhisperKit unload) — memory is the
  binding constraint on Apple Silicon.
* CLI probe: `s2st s2s --file … --target uk` (analogue of
  `s2st stt` / `s2st say`) so the engine is testable without the UI.

### Stage 3 — API fallback with guided registration (only if local gate fails, or as an extra option)

> **Status: ✅ implemented and live-verified 2026-12-28 —
> `native/Sources/S2STCore/S2S/` (`SpeechToSpeech` protocol,
> `KeychainAPIKeyStore`, `GeminiLiveTranslate` WebSocket engine),
> `engine.mode` / `engine.s2s_backend` in `Config`, direct branch in
> `Pipeline`, `s2st s2s --file … --target uk [--validate]` CLI probe,
> Settings → Translation mode with guided key setup (open AI Studio,
> paste key, Validate → Keychain). 45 native tests + 53 MVP tests
> green, `build_app.sh` BUILD SUCCEEDED.
>
> **Stage 3 result (live, 2026-12-28):** key validated in the app UI
> ("Ключ робочий", handshake `setupComplete`); CLI `s2st s2s`:
> ru 10 s phrase → 8.25 s Ukrainian speech, round-trip Whisper text
> correct; en 7 s → 5.75 s Ukrainian, text correct; uk→uk returns
> empty (echo off). Pipeline `s2st run` in direct mode: 5 phrases,
> 2.5–3.0 s per phrase (target 1.5–3 s), no errors.
>
> API quirks found and handled in the engine:
> * Only `?key=` in the WebSocket URL — `alt=json&encoding=proto`
>   makes the server close with 1007 `Unknown name "encoding"`.
> * `task.send` before the socket's `didOpen` fails with "Socket is
>   not connected" → a `SocketOpener` delegate waits for the handshake.
> * **The model never sends `turnComplete`** (confirmed with the
>   official `google-genai` Python SDK too): it streams translated
>   speech at realtime pace, then streams silence forever. The engine
>   ends a phrase after 4 silent 0.25 s chunks (1 s) once speech was
>   seen, and trims trailing silence. If no speech starts within 5 s
>   after `audioStreamEnd` (input already target language, or silence)
>   `translate` returns `[]` instead of waiting for the timeout.
> * Raw `Data` slices are not 2-byte aligned → `loadUnaligned` in the
>   RMS helper and in `WAVFile.read` (was a crash on some WAVs).
>
> **Follow-up (2026-12-28, same day):** the pipeline's direct mode was
> switched from per-phrase (2 s VAD slices) to one continuous
> `GeminiLiveStream` session — the per-phrase translation sounded like
> chopped fragments of phrases. The running pipeline now restarts
> automatically when engine/mode/language/device settings change, a
> stale voice id repairs instead of invalidating the config
> (`Config.loadRepairing`), and `PhraseMailbox` delivers a phrase
> exactly once (was processed twice).

Chosen by the Stage 0 registration-ease score, not by brand:
free tier / trial without a payment card and a key creatable in a
few clicks wins (Gemini Live via AI Studio is the expected
candidate; OpenAI Realtime requires billing and is therefore
last-resort). The provider and its exact signup steps are recorded
in the plan's Inputs once G0 picks it — do not hardcode now.

* `SpeechToSpeech` implementation over the provider's realtime
  WebSocket API (streaming audio in, audio out), target language
  hint from config; phrase-based fallback if the provider has no
  streaming audio-to-audio endpoint.
* **Registration ease is a feature, not documentation:** Settings →
  Translation mode → Direct (cloud) shows, in order: (1) what
  happens (audio leaves the Mac, provider name, pricing/free-tier
  note), (2) a "Get an API key" button opening the provider console
  in the browser, (3) a paste-key field, (4) a Validate button that
  runs a cheap probe request and reports success/failure. Key is
  stored in the **macOS Keychain** (Security framework), never in
  `config.yaml`, never in git, never logged. Cloud mode defaults
  off; switching to it requires a valid key.
* Failures (no key, network, quota, unsupported pair) surface as
  `PipelineEvent.error` with the fix ("add a key in Settings"), and
  the user can fall back to the cascade without restarting.
* Privacy: one clear banner in the mode picker — cloud = audio is
  sent to the provider. No silent upload, ever.

### Stage 4 — UI, config, docs

* Settings → Translation mode: three radio options —
  "Cascade (local, default)", "Direct speech-to-speech (local
  model)", "Direct speech-to-speech (cloud)" — each with its own
  status card (model downloaded / key present). `target.voice`
  picker disabled with an explanation in direct mode (the engine
  owns the voice).
* Popover: current mode indicator; transcript area shows the
  direct-mode placeholder instead of text.
* Localization: all new keys in `Localizable.xcstrings`, all 9
  locales (use `scripts/localize.py` only at dev time; fill gaps by
  hand as in P03_06).
* Docs: new section in `docs/engines.md` (direct S2ST table with
  the G0/G1 results), `docs/research.md` Stage 0 table filled in,
  README + README.uk bullet, `0000_main.md` decision log, this
  plan's status, `.pi/skills/s2st-native/SKILL.md` section.

## Created / changed files

* New (Stage 1, if G0 passes): `mvp/src/s2st/s2s.py` (protocol +
  first implementation), `mvp/config.example.yaml` (`engine.mode` /
  `engine.s2s_backend` keys), `mvp/tests/test_s2s_*.py`.
* New (Stage 2, if G1 passes): `native/Sources/S2STCore/S2S/…`
  (protocol extension, local engine, model downloader),
  `native/Tests/S2STCoreTests/S2STests.swift`.
* New (Stage 3): `native/Sources/S2STCore/S2S/ApiS2SEngine.swift`,
  Keychain helper, Settings onboarding view for the cloud mode.
* Changed (all stages as applicable): `native/Sources/S2STCore/Config.swift`,
  `native/Sources/S2STCore/Pipeline/Pipeline.swift`,
  `native/App/Sources/AppState.swift`, `SettingsView.swift`,
  `Localizable.xcstrings`, `docs/engines.md`, `docs/research.md`,
  `README.md`, `README.uk.md`, `plans/P03_phase_improvements.md`,
  `plans/status_current.md`, `plans/0000_main.md`,
  `.pi/skills/s2st-native/SKILL.md`.

## Tests

* Config validation (Swift + Python, mirroring each other):
  missing new keys → cascade; `direct + local` without a downloaded
  model → clear error, not a crash; `direct + api` without a
  Keychain key → error naming Settings; API keys are never written
  to the YAML file (round-trip test).
* Protocol unit tests with a fake `SpeechToSpeech`: Pipeline takes
  the direct branch, skips STT/MT/TTS, preserves the
  source == target identity skip, propagates engine errors.
* CLI: `s2st s2s --file <phrase.wav> --target uk` produces a
  non-empty WAV; unsupported pair → exit 1 with a readable message.
* `swift test` and `mvp/.venv/bin/python -m pytest -q` green.
* Live acceptance (manual, recorded in this plan when done):
  en → uk and de → ru phrases from a video, original muted
  (`audio.mixer.source: 0.0`), translation audible, no transcript
  in the popover; cloud mode: key added via the guided flow,
  Validate passes, one phrase translated, key removed → mode
  refuses to start with a clear message.

## Acceptance criteria

1. **Default unchanged:** with no new config keys, behaviour is
   byte-for-byte the current cascade; `swift test` / `pytest` pass.
2. **Local first (if G0+G1 pass):** direct mode runs fully offline
   after the one-time model download (no account, no key, no
   network at runtime), speaks `→ uk`, warm latency ≤ 4 s.
3. **API ease (Stage 3):** a user who has never used the provider
   can go from "Direct (cloud)" to a working translation using only
   the in-app buttons (open console → paste key → Validate), with
   the key stored only in the Keychain.
4. **No secret leakage:** no API key appears in `config.yaml`,
   logs, or git history; cloud mode is off by default and its
   audio-egress warning is visible before the first request.
5. **Honest gatekeeping:** if `→ uk` is not available locally, or
   G1 fails, the plan records that and ships API-only (or nothing)
   instead of a local mode that only covers Russian.

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`). Local commits only.

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 3 overview](P03_phase_improvements.md)
* [P03_05 Piper TTS](P03_05_piper_tts_native.md)
* [P03_06 Voice downloads](P03_06_voice_downloads.md)
