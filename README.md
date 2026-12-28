# S2STranslator

🇺🇦 [Українська версія](README.uk.md)

A menu-bar app for macOS (Apple Silicon) that translates the audio of any
app into another language and **speaks the translation out loud** — in
real time, on-device, with no cloud API keys.

You watch a YouTube video, a lecture, a Zoom call — S2STranslator hears
it, understands the language, translates it, and a voice reads it to
you, a couple of seconds behind the original. The original stays muted
by default, so you never hear both at once.

## Why this exists

On 26 December 2026 I surveyed what already exists for macOS: there was
**no ready-made open-source tool** that takes the audio of any app and
speaks a translation. There were subtitles (text only) and cloud
dubbing (Gemini, API key required). S2STranslator is the missing piece:
capture → voice recognition → translation → voice, entirely locally.

## What it can do

- **Real-time, hands-off.** Runs from the menu bar; start/stop with the
  ⌥⌘T hotkey. End-to-end latency is about **1.5–3 s** (measured 1.4–2.4 s).
- **Detects the language by itself.** WhisperKit recognizes speech in
  ~99 languages and figures out which one is playing — no need to tell
  it in advance. Pin a source language if you prefer.
- **Choice of STT engine.** WhisperKit (CoreML, default) or **TinyASR**
  — a 33 MB `en-ru-uk` pack (Telegram, GPL-3.0-or-later) that loads in
  0.1 s and in our tests matched Whisper large-v3-turbo on Ukrainian
  and beat Whisper small on Russian; downloaded from Settings.
- **Pick what to translate.** Choose one app (YouTube, VLC, Zoom…) or
  capture all system audio. No virtual audio driver needed — capture
  uses Core Audio Taps (macOS 14.2+), with ScreenCaptureKit as fallback.
- **Translates on-device.** Apple Translation framework, fully offline.
  Target language **Auto** follows your system language when its pack
  is installed (otherwise Russian, then Ukrainian); manually you can
  pick any language with a translation pack and a voice.
- **Speaks the translation.** Two voice engines: Piper (neural voices,
  like the ones used in the Python MVP) or the system AVSpeech voices.
  Piper voices are downloaded from inside the app (Settings → Languages →
  Voice → the catalog of huggingface.co/rhasspy/piper-voices with progress,
  a language filter — by default the translation language, or all 193 voices
  at once — and a **Listen** button to hear the selected voice before using
  it); system voices are installed in macOS Spoken Content.
  Auto-speed adapts the voice to the length of each phrase so it keeps
  up with the original.
- **Mixer.** Sliders for master / source / translation gain. The
  original is muted by default (`source: 0.0`); raise it only if you
  want to hear both.
- **Local-first, nothing bundled.** Models, translation packs and
  voices download from inside the app on first use; the app ships code
  only. No Python, no Ollama, no mandatory cloud keys.
- **Optional direct speech-to-speech (cloud).** Switch the mode to
  direct voice-to-voice (Gemini Live Translate, free tier): speech in,
  translated speech out — no transcript. Off by default; the API key
  lives only in the Keychain, and the Settings page walks you through
  getting it and validating it. The local cascade stays the default.
- **Runs in 9 UI languages** (en, uk, ru, de, fr, es, pt, zh-Hans, ja),
  optional launch at login, onboarding that walks through permissions
  with deep-links into System Settings.

## Screenshots

Menu-bar popover: live transcript and translation, source, language, mixer.

<img src="docs/screenshots/popover.en.png" width="320" alt="Menu-bar popover with a live transcript and its translation">

Settings: interface language, speech model, voice engine.

<img src="docs/screenshots/settings.en.png" width="520" alt="Settings window: interface, launch, speech model, voice engine">

First-run onboarding:

<img src="docs/screenshots/onboarding.en.png" width="520" alt="Onboarding window: what the app needs to get started">

## Install

Requires macOS 15+, Apple Silicon, and Xcode. Install Xcode from the
Mac App Store (free, Apple ID required) or with Homebrew:

```bash
brew install --cask xcode        # ~15 GB download
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept  # first launch only
sudo xcodebuild -runFirstLaunch  # first launch only
```

(Command Line Tools alone are not enough — the build needs full Xcode.)

Then:

```bash
cd native
brew install espeak-ng xcodegen  # phonemization for Piper + project generator
./scripts/fetch_onnxruntime.sh  # ONNX Runtime 1.32 (Piper inference)
./scripts/fetch_tinyasr.sh      # TinyASR static lib + models (optional STT engine)
./scripts/build_app.sh          # xcodegen → xcodebuild → /Applications
```

On first launch, grant **Screen Recording & System Audio** in System
Settings (two lists on macOS 26) — the app explains what it needs and
links straight there. Then pick an app, pick a target language, and
press Start.

Config lives at
`~/Library/Application Support/S2STranslator/config.yaml` and is edited
from the app's Settings.

## Built with AI agents

S2STranslator was designed and implemented with AI coding agents, and the
repository is structured so other AI agents can maintain it: `AGENTS.md`
holds the working rules, `plans/` holds phase/task plans with decision
logs, and `.pi/skills/` holds area-specific skills. Human review stays
in the loop for decisions and live acceptance.

## License

MIT — see [`LICENSE`](LICENSE). Third-party components (including one
GPL-3.0-or-later component, espeak-ng) are listed in
[`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
