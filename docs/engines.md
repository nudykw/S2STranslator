# Engines: STT / translation / TTS — ru/uk check

Hard project constraint (D1): **target languages are only `ru` and `uk`**.
Any engine without ru/uk is not suitable as the primary one. Verified
2026-12-26.

## STT (speech recognition, source — any language, incl. ru/uk)

| Engine | Languages | Auto-detect | Suitable? |
|---|---|---|---|
| Whisper (mlx-whisper / faster-whisper) | 99, incl. ru/uk | yes | ✅ MVP: primary |
| WhisperKit (FluidAudio was planned earlier) | same | yes | ✅ native stage (D12) |
| Parakeet (FluidAudio v0.9.1) | English only | — | ❌ ru/uk sources not covered; therefore FluidAudio rejected (D12) |
| Moonshine | English only | — | ❌ |
| SenseVoice (sherpa-onnx) | zh/en/yue/ja/ko/ru | yes | ⚠️ no uk |
| **TinyASR** (Telegram, Rust/C) | 75, incl. ru/uk/en (`en-ru-uk` pack 33 MB) | via `tinylid` (separate, 4 MB) | ✅ P03_08 additional engine (`engine.stt: tinyasr`, default whisperkit): our corpus WER ru 0 % / uk 5.45 % / en 1.85 %, 0.080 s/phrase, GPL-3.0-or-later |

## Translation

| Engine | ru/uk | Offline | Suitable? |
|---|---|---|---|
| Argos Translate | ru/uk pairs exist | yes | ✅ MVP: primary |
| NLLB-200 (CTranslate2) | ru/uk | yes | ⚠️ fallback, slower to set up |
| Apple Translation framework | ru/uk | yes | ✅ native stage (Swift only) |
| Ollama LLM (Gemma/Qwen) | yes | yes | ⚠️ fallback, slower, hallucination risk |

## TTS (voice — only ru/uk!)

| Engine | ru | uk | Comment |
|---|---|---|---|
| **Piper** | ✅ denis, dmitri, irina, natasha, ruslan | ✅ lada, mykyta, oleksa, tetiana | ✅ MVP: primary. MIT, fast, offline. Voice quality medium/high as downloaded. |
| AVSpeechSynthesizer | ✅ system ru_RU | ✅ system uk_UA | ✅ native stage; zero dependencies, voices downloaded in System Settings |
| XTTS-v2 (Coqui) | ✅ | ✅ | ⚠️ Phase 3: voice cloning, but heavy, slow on MPS, CPML license (non-commercial) |
| Kokoro | ❌ | ❌ | ❌ excluded: 8 languages, no ru/uk |
| Edge-TTS | ✅ | ✅ | ❌ cloud, breaks local-first |

Piper voices were verified against `huggingface.co/rhasspy/piper-voices`
(folders `ru/ru_RU/*` and `uk/uk_UA/*`); exact quality suffixes
(`medium`/`high`) are checked at download time in M6.

## Output modes — how the translation is voiced (P04_01)

The voice setup wizard (Settings / menu-bar popover / first-run onboarding)
presents the three output modes that exist in the product; the English
values of the wizard keys in `native/App/Resources/Localizable.xcstrings`
are the canonical copy (D24).

| Mode | Config | Pluses | Minuses | Privacy |
|---|---|---|---|---|
| System voice | cascade, `engine.tts: avspeech` | nothing to download, no key, no network, low CPU/RAM | compact quality unless Enhanced/Premium voices are added in System Settings; fewer voices; more robotic | local — audio never leaves the Mac |
| Piper neural voice | cascade, `engine.tts: piper` + downloaded voice | more natural than compact system voices, offline, speed adapted to the phrase, preview | ~63 MB per voice, a matching voice must be downloaded, a bit more CPU/RAM | local — audio never leaves the Mac |
| Cloud speech-to-speech | `engine.mode: direct` (Gemini Live Translate) | most convenient — nothing to choose or download, natural voice-to-voice, free tier needs no card | Gemini API key required, internet, free-tier limits; no transcript control; no offline | **not anonymous** — everything the app captures (all audio) is sent to Google's cloud |

## Direct speech-to-speech (P03_07, additional capability)

Cascade stays the default. Direct S2ST (audio → audio, no intermediate
text) was audited and spiked in 2026-12-28 (see
[`plans/P03_07_direct_s2s.md`](../plans/P03_07_direct_s2s.md)):

| Candidate | `→ uk` | Apple Silicon | Verdict |
|---|---|---|---|
| SeamlessM4T v2 large | ✅ verified | ❌ MPS: degenerate loops (float32/float16); CPU correct but RTF 3.4× | **closed at G1** |
| SeamlessStreaming | ✅ verified | same fairseq2 0.2.1 stack — not attempted | closed |
| Qwen2.5-Omni-7B | ❓ undocumented | no MLX/CoreML port | reserve only |
| Qwen3-Omni-30B | ❌ no `uk`, 70.5 GB | CUDA only | excluded |
| **Gemini Live Translate** (`gemini-4-live-translate`) | ✅ verified | WebSocket, server-side | **shipped** — `engine.mode: direct`, API key in Keychain, free tier, default off |

The shipped mode (`native/Sources/S2STCore/S2S/`) keeps ONE persistent
`BidiGenerateContent` WebSocket session (`GeminiLiveStream`): capture
chunks stream in as 16 kHz PCM, translated 24 kHz PCM streams back
(resampled to 16 kHz) — no VAD slicing (a per-phrase variant produced
chopped fragments; `GeminiLiveTranslate` per-phrase + silence-based end
stays for the `s2st s2s` CLI probe), `echoTargetLanguage: false`.
No local weights, no Python — but audio leaves the Mac, which is why
it is opt-in and the Settings section warns about it.

## Target latencies (MVP, Apple Silicon)

| Stage | Target |
|---|---|
| VAD phrase window | 1–2 s |
| Whisper (mlx, large-v3-turbo) | 0.2–0.5 s per phrase |
| Argos | 0.05–0.3 s |
| Piper | real-time or faster |
| **Total end-to-end** | **1.5–3 s** |

The Windows reference (Ferpajr) achieves 0.2–0.6 s only on NVIDIA GPU with
aggressive chunking — unrealistic on Mac; the target is 1.5–3 s.
