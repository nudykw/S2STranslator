# P04_06: Platform strategy — no Rust rewrite now; demand gate; iOS first

> **Status: ✅ done 2026-12-30 (D22).** No code changes: this plan records
> the decision, the demand gate that would reopen it, and the order in
> which platforms would be approached. Gate counters are tracked in
> `plans/status_current.md`; README (en/uk) and `docs/roadmap.md` state the
> limitations and link the platform request template.

## Goal

Decide deliberately whether S2STranslator should become a
cross-platform / Rust product, so effort goes into distribution and
first-run quality instead of a speculative rewrite, while leaving a
clear, evidence-based path if Windows/Linux demand actually appears.

## Inputs

* 2026-12-30 popularity review (and the user's agreement to all points
  except Apple Developer ID, which is deferred — D19).
* `plans/0000_main.md` — D8/D13/D14/D17/D18 (Apple frameworks in the
  macOS stack; local S2ST closed at G1; WhisperKit/TinyASR);
  `plans/P03_07_direct_s2s.md` (local S2ST gate failure — no free
  local S2S path to port to Rust).
* Alternatives surveyed 2026-12-30: Sokuji, Hermes Live Translator,
  Fraze, RTranslator, Luna Translator, Voxxwire (see P04_02).
* Hardware: macOS Apple Silicon (M1 Max), CachyOS server (no Windows
  machine).

## Decision (D22)

* **Do not rewrite/multiply S2STranslator in Rust now.**
* **No Windows/Linux implementation at this stage.**
* **iOS/iPadOS on Swift is the first candidate** if a second platform
  is ever pursued (same `S2STCore`, WhisperKit/Apple Translation/
  AVSpeech, far lower cost than three OSes from scratch; note iOS
  cannot capture system audio from other apps — it is mic/route and
  file-based translation, so it is a different product surface to
  evaluate).
* **Rust** is considered only after the demand gate, and then only as
  an **extracted engine core** (resampling, VAD, phrase pipeline, model
  download, mixer) behind platform shells — not as a Swift→Rust port.

## Why (facts recorded 2026-12-30)

* The value of the macOS app lives in Apple frameworks, not portable
  code: WhisperKit (CoreML/ANE), Apple Translation (free offline ru/uk
  pairs), AVSpeechSynthesizer, FluidAudio Silero VAD, Core Audio Taps
  per-app capture without a driver, ScreenCaptureKit fallback, SwiftUI
  menu-bar UI. A Rust macOS build would be worse on the same Mac.
* A Windows/Linux build is a new product: WASAPI loopback / per-process
  loopback (Win10 2004+), PipeWire/PulseAudio monitor sources, STT via
  whisper.cpp/faster-whisper, translation via Argos/NLLB or a local LLM
  (Qwen3.5-4B via llama.cpp), TTS via Piper/system voices, tray/GUI,
  auto-update, signing/packaging — plus Windows/Linux audio/device
  testing; there is no Windows test machine here (macOS M1 Max +
  headless Linux server).
* The cross-platform space is already served by Sokuji (Windows/macOS/
  Linux/Chrome/Edge, local WASM/WebGPU + 8 cloud providers), Hermes
  Live Translator (all three OSes, 201 languages, voice cloning),
  Fraze (macOS+Windows, commercial), Voxxwire (Windows), Luna
  Translator (multi-platform). "Cross-platform" alone is not a
  differentiator; the differentiator is "simple native macOS".
* A full Rust port delays P04_01–P04_05 (wizard, README, distribution,
  fast first run, demo) by months and would not make the macOS
  experience better.

## Demand gate (when this plan is revisited)

Reopen the platform question only when **all** of these hold and are
recorded in `plans/status_current.md`:

1. macOS release has sustained traction: **≥ 300–500 GitHub stars** or
   stable monthly release downloads;
2. **≥ 5 independent requests** for Windows/Linux (issues using the
   "platform request" template from P04_05, or equivalent community
   threads), not one person asking twice;
3. the user explicitly asks to pursue a second platform.

If the gate opens:

1. **First choice: iOS/iPadOS** in Swift — reuse `S2STCore`, estimate
   first, validate the capture-surface difference (no system audio of
   other apps on iOS) before building.
2. **Only if the gate specifically demands Windows/Linux**: prototype a
   Rust CLI engine on the Linux server first (`whisper.cpp`/`ort`,
   Piper, Qwen/Argos, `cpal` capture), measure end-to-end latency on
   CPU (target ≤ 2.5 s) **before** any GUI; only if it passes, plan
   Rust core + Tauri/egui shells; note the missing Windows test
   hardware as a prerequisite.
3. Do not start with a GUI framework or a rewrite; keep the macOS Swift
   app as the reference implementation and keep its tests green.

## Implementation steps

- [x] D22 is recorded in `plans/0000_main.md` (added with the plan).
- [x] `.github/ISSUE_TEMPLATE/platform_request.yml` exists (P04_05);
      `plans/status_current.md` has the demand counter
      (`requests: 0, stars: 0, checked 2026-12-30`) with the monthly
      re-check commands.
- [x] README.md / README.uk.md limitations paragraph states macOS 15+
      / Apple Silicon only, no Windows/Linux, no two-way meetings, no
      file mode/subtitles yet; links the platform request template and
      this plan; `docs/roadmap.md` repeats the gate and the order.
      (README text added now, superseding the P04_02 placeholder.)
- [ ] *If/when the gate opens:* write a new plan (`P05_…`) with an
      estimate and a spike gate before committing; do not modify code
      before that. (Not triggered: gate closed — requests 0, stars 0.)
- [x] No Rust code, no new `Package.swift` targets, no GUI toolkit
      dependency added in this phase (docs/templates only).

## Created / changed files

* New: `plans/P04_06_platform_strategy.md` (this file).
* Changed: `plans/0000_main.md` (D22), `README.md`, `README.uk.md`
  (limitations + platform request link — with P04_02),
  `plans/status_current.md` (platform demand counter), issue template
  (with P04_05).

## Tests

* None (decision/documentation only). Verify no code/packaging change:
  `git diff` touches only plans/docs/README/templates; `swift test`
  still green.

## Acceptance criteria

1. D22 is recorded in `plans/0000_main.md` and in README limitations:
   no Rust rewrite now, macOS-only for this phase, demand gate defined.
2. The platform request issue template exists (P04_05) and
   `status_current.md` has a place to count demand.
3. No source code, `Package.swift` targets or GUI dependencies are
   added for other platforms.
4. The revisit procedure (gate criteria + order: iOS first, Rust core
   only after a CPU latency spike) is written down and linked from the
   roadmap/status.

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`).

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_02 README voice modes](P04_02_readme_voice_modes.md)
* [P04_05 Launch kit](P04_05_launch_kit.md)
