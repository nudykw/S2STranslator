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
