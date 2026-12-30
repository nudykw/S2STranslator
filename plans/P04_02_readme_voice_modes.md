# P04_02: README — all voice modes, cloud privacy warning, honest positioning

> **Status: ✅ done 2026-12-30.** README.md / README.uk.md rewritten
> (output-modes table with the wizard copy, honest positioning +
> comparison table, download link first screen, Gatekeeper note,
> build-from-source demoted to a developer section); `docs/roadmap.md`
> Vision replaced; `docs/engines.md` carries the same privacy wording.

## Goal

Make the README (English and Ukrainian) tell the whole truth about how
the translation is voiced, in one table the user can scan in 10
seconds, and describe the product honestly against the alternatives.

## Inputs

* `README.md`, `README.uk.md` — current pitch, feature bullets,
  "Why this exists", "Built with AI agents", Install section.
* `docs/roadmap.md` Vision; `docs/engines.md` TTS and direct sections.
* `plans/0000_main.md` — D11, D16, D17, D20, D23.
* `plans/P04_01_voice_setup_wizard.md` — shared copy for the three
  modes (pluses/minuses/privacy).
* `plans/P04_03_distribution_without_notarization.md` — download link
  and Gatekeeper instructions.
* `plans/P03_07_direct_s2s.md`, `P03_08_tinyasr_stt.md` — facts for
  the positioning table and cloud mode description.

## Design

### 1. All voice / output modes in one place

A new section (e.g. **"How the translation is voiced — output modes"** /
**"Як озвучується переклад — способи озвучки"**) right after the intro,
with a table like this (exact wording is the same copy as the wizard
from P04_01 — the canonical copy is the wizard's EN strings in
`Localizable.xcstrings`, D24):

| Mode | How it works | Pluses | Minuses | Privacy |
|---|---|---|---|---|
| **System voice** (AVSpeech) | local cascade; macOS built-in voices | nothing to download, no key, works at once, low CPU/RAM | compact quality unless Enhanced/Premium voices are downloaded manually in System Settings; few voices; more robotic | Local — audio never leaves the Mac |
| **Piper neural voice** | local cascade; Piper ONNX + espeak-ng bundled with the app; voices download from inside the app (193 on HF; ru 5, uk 6) | natural-sounding, offline after download, auto-speed, preview before use | voice download ~63 MB each; needs bundled ONNX Runtime + espeak-ng; a bit more CPU/RAM; espeak-ng is GPL-3.0-or-later | Local — audio never leaves the Mac |
| **Cloud direct speech-to-speech** (Gemini Live Translate) | opt-in `engine.mode: direct`; one WebSocket, speech in → speech out, no transcript | **the most convenient**: nothing to choose or download, natural voice-to-voice, free tier in Google AI Studio without a card | **requires a Gemini API key** (Keychain), internet, free-tier limits; no transcript/control; no offline | **Not anonymous: everything the app hears (all captured audio) is sent to Google's cloud** |

Follow the table with three explicit bullets:

* By default S2STranslator is **local-first** (cascade, no cloud key
  required).
* The **cloud voice is the most convenient** way to start, **but it
  needs an API key and is not anonymous — everything you hear through
  the app is sent to the cloud** (Google, for Gemini Live Translate).
* You can switch the mode at any time from the **Voice setup wizard**
  (P04_01) or Settings; changing the mode restarts the pipeline with
  the new configuration.

Update the older feature bullets so they point to this table instead of
repeating "two voice engines: Piper or AVSpeech".

### 2. Honest positioning

Replace the "Why this exists" claim ("there was no ready-made
open-source tool…") in `README.md`, `README.uk.md` **and
`docs/roadmap.md` Vision** with an accurate statement, e.g.:

*"S2STranslator is a native macOS (Apple Silicon) menu-bar app that
takes the audio of any app, translates it on-device and speaks the
translation out loud — without a virtual audio driver and without a
mandatory cloud key."*

Add a short **"How it compares (December 2026)"** table with the known
alternatives (checked 2026-12-30):

| Tool | Platforms | Local? | Notes |
|---|---|---|---|
| Sokuji (AGPL-3.0) | Windows, macOS, Linux, Chrome/Edge | yes (WASM/WebGPU local inference) + 8 cloud providers | two-way meetings; 44 ASR + 75 MT + 137 TTS local models; sends analytics to PostHog per README |
| Hermes Live Translator | macOS (Apple Silicon), Windows, Linux | hybrid: MLX/Qwen3.5-4B local, or cloud | 201 languages, voice cloning, meetings |
| Fraze | macOS, Windows | on-device | commercial: 30 free minutes, then $29.99 / $2.99 month |
| RTranslator | Android | mostly (one closed lib in 2.x) | phone, 6 GB RAM |
| Luna Translator (community) | Web, iOS, macOS, Android (Apache-2.0) | BYOK cloud (OpenAI/Gemini/Luna) | official app is commercial |

State the real differentiators: native SwiftUI menu-bar app; per-app
capture via Core Audio Taps without a virtual driver; Apple Translation
offline; system voice / Piper local voices; TinyASR pack (en-ru-uk);
1.5–3 s latency on Apple Silicon; no Python, no mandatory keys.
State the real limitations in plain words: macOS 15+, Apple Silicon
only; no Windows/Linux; no two-way meeting interpretation; file mode
and subtitles are not implemented yet (P03_03/P03_04 are on-demand
plans).

### 3. First screen: download, screenshots, demo

- Put a **Download for macOS (Apple Silicon)** button/link to the
  latest GitHub Release asset at the top of the README (next to the
  one-line pitch), before any build-from-source instructions.
- Keep the build-from-source steps but move them after the download
  and point developers to `CONTRIBUTING.md`/`native/README.md`.
- Reference the demo video/GIF from P04_05 and the screenshots; add the
  Gatekeeper tip (right-click → Open, or the `xattr` command) from
  P04_03.
- Fix the "Built with AI agents" paragraph so it is honest process
  context, not the main pitch.

### 4. Docs consistency

- `README.uk.md` must mirror `README.md` section by section (existing
  convention); at minimum the modes table, cloud warning, positioning
  and download link must be identical in meaning.
- `docs/engines.md`: update the TTS/direct sections to the same
  wording ("cloud most convenient, key required, not anonymous — all
  captured audio goes to the cloud").
- `docs/roadmap.md`: replace the outdated Vision claim.

## Implementation steps

- [x] Wrote the voice-modes table + three bullets (canonical wizard
  copy from `Localizable.xcstrings`, D24; EN + UK).
- [x] Replaced "Why this exists" with the accurate pitch; added
  "How it compares (December 2026)" with Sokuji, Hermes Live
  Translator, Fraze, RTranslator, Luna Translator + real differentiators
  and explicit limitations; replaced the roadmap Vision claim.
- [x] Download link to the latest release at the top (first screen);
  Gatekeeper tip (right-click → Open / `xattr -dr com.apple.quarantine`,
  plus the after-update permissions note); build-from-source moved to
  "Build from source (developers)".
- [x] Placeholder line for the demo video/GIF and audio samples in the
  Screenshots section (assets come with P04_05).
- [x] `docs/engines.md` output-modes section uses the same copy
  (added in P04_01); all relative links and anchors checked.
- [x] Proofread: README.md and README.uk.md have the same 8 sections
  and the same facts; `grep` for the old "no ready-made" wording is
  clean in README.md, README.uk.md and docs/roadmap.md.

## Created / changed files

* Changed: `README.md`, `README.uk.md`, `docs/roadmap.md`,
  `docs/engines.md`.
* New: none (unless the comparison/launch docs from P04_05 add
  `docs/launch/*`).

## Tests

* Docs only: `swift test` is not affected, but run the existing test
  suite once to confirm no accidental code change; check every link in
  the README (relative files exist, GitHub Releases URL resolves after
  a release is published); compare EN/UK section headings side by side.

## Acceptance criteria

1. `README.md` contains one table listing **all three** output modes
   with pluses and minuses; the cloud row/bullets say it is the most
   convenient, requires an API key and is **not anonymous — everything
   captured goes to the cloud**.
2. The claim "there was no ready-made open-source tool" is gone from
   README (en/uk) and `docs/roadmap.md`, replaced by an accurate pitch
   plus a comparison table with at least Sokuji, Hermes Live
   Translator, Fraze, RTranslator and Luna Translator; explicit
   limitations are listed.
3. A visible **Download for macOS (Apple Silicon)** link to the latest
   release is on the first screen; build-from-source is clearly the
   developer path; Gatekeeper steps are documented.
4. `README.uk.md` mirrors the English README; `docs/engines.md` uses
   the same privacy wording.
5. All links resolve; no stale "no existing tool" wording remains
   (`grep`).

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`).

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_01 Voice setup wizard](P04_01_voice_setup_wizard.md)
* [P04_03 Distribution](P04_03_distribution_without_notarization.md)
