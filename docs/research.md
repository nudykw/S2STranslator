# Research: what already exists

Verified 2026-12-26 via GitHub API + README. Main conclusion: **there is no
ready-made open-source tool for macOS that takes any app's audio and speaks
a translation.** There are subtitles (text) and cloud dubbing (Gemini API).

## macOS, open source

| Project | What it does | Audio or text | Local? |
|---|---|---|---|
| `KazKozDev/live-translation` (54★, MIT) | BlackHole → MLX-Whisper → Gemma 4 (Ollama) → original+translation overlay | text | yes |
| `loop-rogue/realtime-audio-transcriber` (7★, Apache-2.0) | BlackHole → Whisper streaming (LocalAgreement) → Ollama | text | yes |
| `baijunjie/realtime-translator` (5★) | sherpa-onnx (Silero VAD + SenseVoice), macOS/iOS/web | text | yes |
| `gordonxc/gemini-osd-subtitles` (4★, Swift) | ScreenCaptureKit → Gemini Live API → overlay | text | no, Gemini key |
| `hewigovens/hearvia` | app/mic audio → subtitles | text | OpenAI Realtime |

## Dubbing with voice (not local macOS)

| Project | Platform | Stack | Comment |
|---|---|---|---|
| `msmahdinejad/avorythm` (104★, MIT) | Windows/macOS/Linux, Electron | Gemini 3.5 Live / Whisper→Gemini Flash TTS | **closest analogue**, but cloud: needs a Gemini API key |
| `Ferpajr/realtime-voice-translator` (5★, MIT) | **Windows only** | WASAPI loopback → Whisper + NLLB-200 + Piper, ~0.2–0.6 s on GPU | pipeline reference; on Mac WASAPI is replaced by BlackHole |
| `SamirPaulb/real-time-voice-translator` (448★) | desktop | voice-to-voice with tone preservation | not system audio from a video player |
| `Translate-It` (315★) | Chrome/Firefox | live tab dubbing | browser only, not the whole system |

## Research models

- **SeamlessM4T / SeamlessStreaming** (Meta, `facebookresearch`) — direct
  speech-to-speech, PyTorch/CUDA, not packaged for Mac. Not MVP.
- **Qwen2.5-Omni and similar** — speech-to-speech, CUDA/cloud. Not MVP.

## Components that will be useful

- **FluidAudio** (Swift, Apache-2.0, 3.4k★) — ASR on Apple Silicon
  (Parakeet/Whisper). Parakeet is English-only; ru/uk needs Whisper.
- **WhisperKit** (Argmax, Swift, CoreML) — Whisper on Apple Silicon.
- **BlackHole** (exist, GPL-3.0) — virtual audio device for capturing
  system audio.
- **Kokoro** (Apache-2.0) — fast TTS, but only 8 languages: en/es/fr/hi/it/ja/pt/zh —
  **no ru/uk, excluded** (see `engines.md`).
- **Piper** (MIT) — TTS, ru and uk voices verified in the
  `rhasspy/piper-voices` catalog (HF).

## Conclusion

The Whisper → translation → Piper cascade can be assembled on Mac: all
links are open source and work on Apple Silicon. What is missing is exactly
the assembly: capture + mixer + UI + handling the fact that macOS cannot
mute the original per app (no per-app output selection). That is what this
project builds.

## Direct speech-to-speech audit (P03_07 Stage 0, 2026-12-28)

Verified from primary sources only: HF model cards, the
`facebookresearch/seamless_communication` repo and its card YAMLs,
Qwen cards/papers, `ai.google.dev` docs (billing, pricing, live-api,
live-translate, api-key). GitHub repo search for MLX ports of
SeamlessM4T / Qwen2.5-Omni: **none found**.

| Candidate | S2ST `X → ru` / `X → uk` | License | Size | Apple Silicon runtime | Latency shape | Voice |
|---|---|---|---|---|---|---|
| SeamlessM4T v2 large (offline) | ✅ both — card language table: `rus`/`ukr` Source **and** Target `Sp, Tx` | CC-BY-NC-4.0 | 9.2 GB safetensors (11.4 GB fairseq2 `.pt`) | PyTorch + fairseq2; fairseq2 prebuilt wheels exist for Apple silicon; **MPS support unproven**; no MLX/CoreML port | batch / phrase | fixed voice (`vocoder_v2`) |
| SeamlessStreaming 2.5B | ✅ both — 36 speech-output targets; `unit_langs` in `cards/seamless_streaming_unity.yaml` lists `rus` + `ukr` | CC-BY-NC-4.0 | 7.9 GB (unity 3.6 GB + monotonic decoder 4.3 GB) | PyTorch + fairseq2 + SimulEval; same MPS question | streaming (simultaneous) | non-expressive by default; unified "Seamless" variant adds expressive vocoder (preserves speaker prosody) |
| Qwen2.5-Omni-7B | ❓ **unproven** — card, arXiv:2503.20215 and blog enumerate no speech input/output language list; `uk` not documented | Apache-2.0 | 22.4 GB | Transformers / vLLM-Omni (CUDA); no MLX/CoreML port found | streaming (chunked) | Talker-generated, prompt-controlled |
| Qwen3-Omni-30B-A3B-Instruct | ❌ card: speech input 19 (ru, **no uk**), speech output 10 (ru, **no uk**) | Apache-2.0 | 70.5 GB | vLLM-Omni (CUDA) | streaming | — |
| Gemini Live / Live Translate (cloud) | ✅ both — live-translate supported-languages table: `ru`, `uk` | Google ToS; free tier = "used to improve our products" | server-side | WebSocket (`BidiGenerateContent`) | realtime | instant voice replication (mirrors speaker) or 2000+ preset voices |

**Gate G0 — PASS (local track).** The Seamless family covers `→ uk`.
Both local options are **CC-BY-NC-4.0 (non-commercial only)** — fine
for this personal project; revisit if distribution intent changes.
Stage 1 spike order: **SeamlessM4T v2 first** (simplest install,
`m4t_predict` CLI — proves whether fairseq2 runs on MPS at all), then
**SeamlessStreaming**. Qwen2.5-Omni is a reserve only, and only after
a hands-on test proves `uk` (docs do not).

**Cloud fallback pre-selected: Gemini Live Translate.** Native Audio
is **free of charge on the Free Tier** (pricing page); new accounts
start on the Free Tier, payment method only for the paid tier
(billing page); key via `aistudio.google.com/apikey` (Google
sign-in). OpenAI Realtime was not audited in Stage 0 — last resort
only.
