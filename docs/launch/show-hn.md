# Show HN — facts, checklist, outline

> Draft skeleton only (D27). The owner writes the final title, post and
> every reply in their own words; HN asks for no generated/AI-edited text.

## Preconditions

- P04_03 release published (v0.3.0 zip + `.sha256` on GitHub Releases).
- P04_04 fast first run measured (Next → first phrase ≤ 60 s).
- Prelaunch checklist passed (`prelaunch-checklist.md`).

## HN 2026 rules to respect

- Something people can run without signups — the download + Gatekeeper
  steps must work for a stranger.
- Author present in the thread all day; replies written by the owner.
- No asking for upvotes/comments.
- AI-agent-built origin may be mentioned honestly as process, not as the
  pitch.
- Best window: weekday morning US Eastern.
- Do not repost the same thing; a second Show HN only for a significant
  overhaul.

## Facts to put in the post/first comment (pick, don't dump)

- Native SwiftUI menu-bar app, macOS 15+, Apple Silicon only, MIT.
- Per-app capture via Core Audio Taps (no virtual audio driver),
  ScreenCaptureKit fallback.
- Offline Apple Translation; STT: WhisperKit (CoreML) or TinyASR
  (`en-ru-uk`, 33 MB, GPL-3.0-or-later); voices: macOS AVSpeech or
  local Piper (193-voice catalog downloaded in-app).
- Optional cloud mode: Gemini Live Translate, key in Keychain, opt-in,
  **not anonymous** — all captured audio goes to Google's cloud. Local
  cascade is the default.
- Latency 1.5–3 s (measured 1.4–2.4 s).
- First run: ~39 MB TinyASR + system voice (Fast start preset); WhisperKit
  + Piper = Best quality upgrade.
- Limitations (say them plainly): macOS only, no Windows/Linux, no
  two-way meeting interpretation, file mode & subtitles not yet.
- Comparison exists in the README (Sokuji, Hermes Live Translator, Fraze,
  RTranslator, Luna Translator).
- Assets: demo GIF `docs/demo/demo.gif`, audio samples
  `docs/demo/input-en.wav` → `output-ru.wav` / `output-uk.wav`,
  screenshots in `docs/screenshots/`.

## Title — skeleton (owner's own wording)

`Show HN: S2STranslator – <one concrete sentence: what it does for any
macOS app>`

## First comment — outline

1. What it is and why it exists (the owner's honest motivation, one
   paragraph).
2. How it works (capture → VAD → STT → translation → voice → mixer) and
   what runs on-device vs. the optional cloud mode.
3. What to try first (Fast start preset, 1-minute path; how to switch
   modes via the voice wizard).
4. Honest limitations and what it compares to.
5. Tech notes (SwiftUI, Core Audio Taps, CoreML, Apple Translation,
   Piper ONNX, TinyASR).
6. How it was built (AI agents in the loop, human review for decisions
   and live acceptance) — process context, not the pitch.
7. Ask for feedback (what to improve, which platform/features matter).
