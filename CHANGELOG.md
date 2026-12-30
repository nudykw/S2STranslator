# Changelog

Format: one `## [version] — date` section per release, newest first
(Keep a Changelog style; the section for the pushed tag becomes the
GitHub Release notes — `.github/workflows/release.yml` extracts it).

## [Unreleased]

## [0.3.0] — unreleased (target: first CI-built release)

### Added

- **Voice setup wizard** (P04_01): a wizard window reachable from Settings,
  the menu-bar popover and the first-run onboarding that describes all
  three output modes (system voice, Piper neural voice, cloud
  speech-to-speech) with their pluses, minuses and privacy terms, lets you
  configure and preview the chosen one, and applies it to the running
  pipeline. Cloud direct mode requires an explicit consent checkbox on
  every Apply; Cancel/close changes nothing.
- **Output modes in the README** (P04_02): one table with all three modes,
  the cloud privacy warning ("not anonymous — all captured audio goes to
  Google's cloud"), an honest December 2026 comparison table and explicit
  limitations; a download link and Gatekeeper instructions on the first
  screen.
- Core: `VoiceSetupMode` mapping/gating in `S2STCore`; `Config.requiresPipelineRestart`
  now includes `target.voice` (a voice change restarts a running pipeline).

### Fixed

- The voice wizard reopening on its last step (SwiftUI `@State` reuse);
  the wizard window not closing after Apply when the app was not frontmost.
- A change of only `target.voice` did not restart the running pipeline.

## [0.2.0] — 2026-12-28

### Added

- Direct speech-to-speech mode via Gemini Live Translate (opt-in
  `engine.mode: direct`, API key in the Keychain, explicit audio-egress
  warning, default off).
- TinyASR as an alternative STT engine (`engine.stt: tinyasr`, 33 MB
  `en-ru-uk` pack, GPL-3.0-or-later).
- In-app Piper voice downloads: a catalog of 193 voices from
  `huggingface.co/rhasspy/piper-voices` with progress and preview.

## [0.1.0] — 2026-12-27

### Added

- First public release: native macOS (Apple Silicon) menu-bar app —
  per-app capture via Core Audio Taps (ScreenCaptureKit fallback),
  FluidAudio Silero VAD, WhisperKit STT, offline Apple Translation, Piper
  and AVSpeech voices, the 3-slider mixer, 9 UI languages, onboarding.

## Version bump checklist

1. Update `native/App/project.yml` → `CFBundleShortVersionString` and
   `CFBundleVersion`.
2. Regenerate the committed `native/App/Info.plist`:
   `cd native/App && xcodegen generate` (and commit it).
3. Add the `## [X.Y.Z] — YYYY-MM-DD` section in this file (it becomes the
   release notes).
4. Commit; then push the tag `vX.Y.Z` — a user action, never automated
   (AGENTS.md publishing rule, D25).
5. The `release.yml` workflow builds on a macOS arm64 runner, ad-hoc
   signs, zips, writes `.sha256` and creates a **draft** GitHub release;
   the user reviews and publishes it.
6. After publishing: verify the download on a clean Mac (P04_03 checklist)
   and update `plans/status_current.md`.
