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
