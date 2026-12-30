# S2STranslator

🇺🇦 [Українська версія](README.uk.md)

A native macOS (Apple Silicon) menu-bar app that takes the audio of any app,
translates it on-device and **speaks the translation out loud** — in real
time, without a virtual audio driver and without a mandatory cloud key.

**[⬇ Download for macOS (Apple Silicon)](https://github.com/nudykw/S2STranslator/releases/latest)**

▶ **[Watch the 46 s demo on YouTube](https://youtu.be/KyoedkkuXUk)**

You watch a YouTube video, a lecture, a Zoom call — S2STranslator hears
it, understands the language, translates it, and a voice reads it to
you, a couple of seconds behind the original. The original stays muted
by default, so you never hear both at once.

<img src="docs/demo/demo.gif" width="560" alt="S2STranslator: menu-bar popover, settings and first-run onboarding">

> **First launch note.** Release builds are not Developer-ID signed yet,
> so macOS will say it "could not verify" the app. Get past Gatekeeper
> one of two ways: right-click (Control-click) the app → **Open** →
> **Open**, or after moving it to Applications run
> `xattr -dr com.apple.quarantine /Applications/S2STranslator.app`.
> A release ships `S2STranslator-<version>.dmg` (open it and drag the app
> to Applications) as well as `S2STranslator-<version>.zip`, each with a
> `.sha256`; verify the download with
> `shasum -a 256 -c S2STranslator-<version>.dmg.sha256` (or `.zip.sha256`).
> After an update, grant the audio permission again — and re-enter the
> Gemini API key if the app asks (builds are ad-hoc signed, so macOS
> ties permissions to the exact build).

## How the translation is voiced — output modes

Every way S2STranslator can voice a translation, with the trade-offs
stated plainly (the same wording as the in-app **Voice setup wizard**):

| Mode | How it works | Pluses | Minuses | Privacy |
|---|---|---|---|---|
| **System voice** (local) | macOS built-in AVSpeech voices; works immediately. Download: nothing (macOS built-in). | Pluses: nothing to download, no key, no network, low CPU/RAM. | Minuses: compact quality unless Enhanced/Premium voices are added in System Settings; fewer voices; more robotic. | Privacy: local — audio never leaves the Mac. |
| **Piper neural voice** (local) | Local neural TTS (Piper ONNX + espeak-ng bundled); voices download in-app. Download: ~63 MB per Piper voice. | Pluses: more natural than compact system voices, offline, speed adapted to the phrase, preview. | Minuses: ~63 MB per voice, a matching voice must be downloaded, a bit more CPU/RAM. | Privacy: local — audio never leaves the Mac. |
| **Cloud speech-to-speech** (Gemini) | Gemini Live Translate: speech in → translated speech out. Download: nothing — an API key is all you need. | Pluses: most convenient — nothing to choose or download, natural voice-to-voice, free tier needs no card. | Minuses: Gemini API key required, internet, free-tier limits; no transcript control; no offline. | Privacy: **NOT anonymous** — everything the app captures (all audio) is sent to Google's cloud. |

* **Local-first by default.** The default is the cascade — on-device
  speech recognition → on-device Apple Translation → local voice — with
  no cloud key required.
* **The cloud voice is the most convenient** way to start, **but it
  needs an API key and is not anonymous — everything the app hears is
  sent to the cloud** (Google, for Gemini Live Translate).
* You can switch the mode at any time from the **Voice setup wizard**
  (Settings, the menu-bar popover, or the first-run onboarding) or from
  Settings; changing the mode restarts the pipeline with the new
  configuration.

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
- **Speaks the translation.** Three output modes — system voice, Piper
  neural voices (193-voice catalog downloaded from inside the app, with
  preview and auto-speed), or opt-in cloud speech-to-speech: see
  [How the translation is voiced](#how-the-translation-is-voiced--output-modes).
- **Fast first run.** A fresh install starts with the **Fast start**
  preset — the ~39 MB TinyASR `en-ru-uk` pack plus the system voice (no
  account, no key) — so you hear a translation within about a minute;
  **Best quality** (WhisperKit + a Piper voice) is a one-click upgrade in
  onboarding or later in Settings. The first-run chooser also offers the
  cloud mode via the wizard.
- **Voice setup wizard.** Opened at any time from Settings or the
  menu-bar popover: describes each output mode with its pluses, minuses
  and privacy terms, lets you configure and preview the chosen one, and
  applies it to the running pipeline.
- **Mixer.** Sliders for master / source / translation gain. The
  original is muted by default (`source: 0.0`); raise it only if you
  want to hear both.
- **Local-first, nothing bundled.** Models, translation packs and
  voices download from inside the app on first use; the app ships code
  only. No Python, no Ollama, no mandatory cloud keys.
- **Runs in 9 UI languages** (en, uk, ru, de, fr, es, pt, zh-Hans, ja),
  optional launch at login, onboarding that walks through permissions
  with deep-links into System Settings.
- **Update check.** Settings → About shows the app version and asks GitHub
  Releases whether a newer release exists (silent check at launch + a
  manual button). No Sparkle yet: builds are ad-hoc signed, so after an
  update you re-grant the audio permission anyway.

## How it compares (December 2026)

| Tool | Platforms | Local? | Notes |
|---|---|---|---|
| Sokuji (AGPL-3.0) | Windows, macOS, Linux, Chrome/Edge | yes (WASM/WebGPU local inference) + 8 cloud providers | two-way meetings; 44 ASR + 75 MT + 137 TTS local models; sends analytics to PostHog per its README |
| Hermes Live Translator | macOS (Apple Silicon), Windows, Linux | hybrid: MLX/Qwen3.5-4B local, or cloud | 201 languages, voice cloning, meetings |
| Fraze | macOS, Windows | on-device | commercial: 30 free minutes, then $29.99 / $2.99 a month |
| RTranslator | Android | mostly (one closed library in 2.x) | phone app, needs ~6 GB RAM |
| Luna Translator (community) | Web, iOS, macOS, Android (Apache-2.0) | BYOK cloud (OpenAI/Gemini/Luna) | the official app is commercial |

What S2STranslator brings that the others do not combine: a native
SwiftUI menu-bar app; per-app capture through Core Audio Taps without a
virtual audio driver; offline Apple Translation; local system voice and
Piper voices; the TinyASR `en-ru-uk` pack; 1.5–3 s latency on Apple
Silicon; no Python, no mandatory cloud keys.

What it does **not** do: macOS 15+ on Apple Silicon only (no Windows,
no Linux); no two-way meeting interpretation; file mode and subtitles
are not implemented yet (they are on the [roadmap](docs/roadmap.md) as
on-demand plans). Windows/Linux is not planned at this stage: a
[platform request issue](https://github.com/nudykw/S2STranslator/issues/new?template=platform_request.yml) is counted against a demand gate
(≥ 300–500 GitHub stars and ≥ 5 independent requests; iOS/iPadOS in
Swift comes first if the gate opens, a Rust core only after a CPU
latency spike — see the [platform strategy](plans/P04_06_platform_strategy.md)).

## Screenshots

Menu-bar popover: live transcript and translation, source, language, mixer.

<img src="docs/screenshots/popover.en.png" width="320" alt="Menu-bar popover with a live transcript and its translation">

Settings: interface language, speech model, voice engine.

<img src="docs/screenshots/settings.en.png" width="520" alt="Settings window: interface, launch, speech model, voice engine">

First-run onboarding:

<img src="docs/screenshots/onboarding.en.png" width="520" alt="Onboarding window: what the app needs to get started">

Demo video (46 s, with sound): [YouTube](https://youtu.be/KyoedkkuXUk) ·
[docs/demo/demo.mp4](docs/demo/demo.mp4) —
English speech plays, the menu-bar popover transcribes and translates it
live on-device (TinyASR → Apple Translation → Piper), then the voice
setup wizard and Settings are shown. The single audio track is rendered by
the same pipeline (`s2st say --engine piper`, macOS `say` for the source),
not recorded from the speakers: the English original plays quietly under
the noticeably louder Russian translated voice.

Before/after audio samples (the same phrase: English source →
Russian/Ukrainian voice): [input-en.wav](docs/demo/input-en.wav) →
[output-ru.wav](docs/demo/output-ru.wav) ·
[output-uk.wav](docs/demo/output-uk.wav).

## Build from source (developers)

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

## How this was built

S2STranslator was designed and implemented with AI coding agents, and the
repository is structured so other agents can maintain it: `AGENTS.md`
holds the working rules, `plans/` holds phase/task plans with decision
logs, and `.pi/skills/` holds area-specific skills. Human review stays
in the loop for decisions and live acceptance.

## License

MIT — see [`LICENSE`](LICENSE). Third-party components (including one
GPL-3.0-or-later component, espeak-ng) are listed in
[`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
