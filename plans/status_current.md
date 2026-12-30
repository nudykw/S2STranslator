# Current status

> **Last check: 2026-12-28** — Phase 1 (Python MVP) and Phase 2 (native
> stage) accepted; P03_05 (Piper TTS), P03_06 (in-app voice downloads),
> P03_07 (direct speech-to-speech, Gemini Live Translate) and P03_08
> (TinyASR STT) implemented and verified live.
>
> **Plan update 2026-12-30** — Phase 4 (product improvement) agreed with
> the user: P04_01–P04_06 planned (voice setup wizard, README voice modes
> and cloud privacy warning, distribution without notarization, fast
> first run, launch kit, platform strategy; D19–D23). Grill rounds 1–2
> settled D24–D28 (2026-12-30).
>
> **P04_01 done 2026-12-30 (✅)** — `S2STCore/VoiceSetup.swift`
> (`VoiceSetupMode` mapping/gating, `Config.requiresPipelineRestart` now
> includes `target.voice`), `VoiceWizardView.swift` (`VoiceModeChooser`
> + 4-step wizard), window `voice-wizard` opened on demand from Settings
> / popover / onboarding (new onboarding voice step, no auto-open, no
> flag); 9 locales updated (new English keys), `swift test` 69 passed,
> app build OK. Live via AX: wizard UI walkthrough (intro, cards, three
> configure steps, summary, Cancel leaves config untouched) and Apply of
> all three modes (system / Piper with preview / cloud with live key
> validation), pipeline restarted each time, original `config.yaml`
> restored identically. Two fixes found live: `@State` reuse on reopen
> (`wizardSession` id) and wizard not closing after Apply when not
> frontmost (`dismissWindow`). Not clicked live: menu-bar popover button
> (status item in macOS 26 overflow) and the onboarding step (needs a
> fresh onboarding run).
>
> **P04_02 done 2026-12-30 (✅)** — README.md / README.uk.md rewritten
> (output-modes table with canonical wizard copy + three bullets,
> honest positioning with the December 2026 comparison table and
> limitations, download link + Gatekeeper note on the first screen,
> build-from-source in a developer section), docs/roadmap.md Vision
> replaced, links/anchors checked, old "no ready-made" claim gone.
>
> **P04_03 implemented 2026-12-30 (🔄 tag push + clean-Mac check
> pending)** — `.github/workflows/ci.yml` and `release.yml` (macos-15
> arm64; release = tag → ad-hoc build → zip + `.sha256` → **draft**
> release; tag must match `CFBundleShortVersionString`), `build_app.sh`
> CI knobs (`DEST`, `OPEN_APP=0`, `SIGN_MODE=adhoc`, failure propagation),
> `fetch_tinyasr.sh SKIP_MODELS=1`, `CHANGELOG.md` (0.1.0/0.2.0/0.3.0 +
> bump checklist), version bumped to **0.3.0 (build 3)**, README/uk
> `.sha256` + after-update notes. Local Release path verified (ad-hoc,
> no Homebrew deps, spctl rejected as expected). Not done (user gates):
> push `v0.3.0`, publish the draft release, clean-Mac checklist.
>
> **P04_04 done 2026-12-30 (✅, onboarding live pass done)** —
> `S2STCore/FirstRunPreset.swift` (`fastStart`/`bestQuality`/`cloud`,
> `needsFirstRunPreset(configURL:)`) + 6 tests (swift test 75 passed);
> `AppState` applies fast-start when `config.yaml` is missing (validated,
> saved, logged); onboarding uses the shared `VoiceModeChooser` with a
> download line per mode, "Далее" confirms the preset, preset-aware
> components step (TinyASR ~39 MB progress + translation-pack rows;
> WhisperKit + Piper catalog; cloud → wizard); README/uk updated. Live:
> fresh-install simulation verified (fast-start written, pipeline started
> in ~1.6 s with TinyASR + AVSpeech, no "No Piper voice" warning,
> original config restored); onboarding live pass via a temp-bundle copy:
> chooser → fast start applied, components step, 39 MB TinyASR download
> in 11.2 s with progress, Best quality applied (WhisperKit + Piper), back
> to fast start; Done-close bug fixed (`dismissWindow("onboarding")`).
> Automatic path ≈ 12.8 s (download + pipeline start) ≪ 60 s; config and
> models restored.
>
> **P04_05 done 2026-12-30 (✅; demo on YouTube, repo metadata applied
> after the owner's OK)** — `docs/demo/{input-en.wav,output-ru.wav,output-uk.wav,
> demo.gif,demo.mp4}` (real Piper samples, 12 s GIF, 46 s demo video
> recorded with `screencapture -v` over a neutral backdrop +
> pipeline-rendered audio per D27), `docs/social-preview.png` 1280×640,
> README/uk updated (GIF, video + audio links), `CONTRIBUTING.md`,
> `SECURITY.md`, `.github/ISSUE_TEMPLATE/*` (bug/feature/platform-
> request/config), `docs/launch/` (index, Show HN, Product Hunt, Reddit,
> X, prelaunch checklist, repo metadata). Metadata: `gh repo edit`
> (description, homepage, 12 topics) and Discussions applied 2026-12-30
> after the owner's OK; social preview upload remains manual. After
> posting — record results.
>
> **P04_06 done 2026-12-30 (✅, D22)** — decision record only, no code:
> README.md / README.uk.md limitations now state macOS 15+ / Apple Silicon
> only, no Windows/Linux, no two-way meetings, no file mode/subtitles yet,
> link the platform request issue template and this plan; `docs/roadmap.md`
> repeats the demand gate + order (iOS first, Rust core only after the gate
> and a CPU latency spike); status_current has the platform demand counter
> (`requests: 0, stars: 0, checked 2026-12-30`) with monthly re-check
> commands. No Rust code, no Package.swift targets, no GUI deps added;
> `swift test` still green (75). Phase 4 complete except owner gates:
> P04_03 tag push + clean-Mac, P04_04 onboarding live pass, P04_05
> social-preview upload (manual) and the actual launch posts.

> **Release 2026-12-30:** `v0.3.0` tag pushed and the GitHub Release
> **published** (assets `S2STranslator-0.3.0.zip` / `.dmg` + `.sha256`;
> `releases/latest` → v0.3.0). Social preview uploaded by the owner;
> `release.yml` now also builds a dmg for future tags. Workflow fixes found on the way: select
> Xcode 26 on the runner (default 16.4 SDK lacks the macOS 26 Translation
> APIs); `PiperTests` now `.enabled(if:)` the gitignored `mvp/voices`
> dir so `ci.yml` passes on a fresh checkout. Remaining P04_03 item: the
> clean-Mac checklist. `demo.mp4` re-muxed with two separate audio tracks
> (ru default / en original); the YouTube upload still has the old mixed
> track.

> **P04_07 done 2026-12-30 (✅, D29)** — lightweight update check:
> `S2STCore/UpdateChecker.swift` (+4 tests, swift test 79 passed),
> `AppState.checkForUpdates()` (silent at launch + manual button),
> Settings → About "Updates" section ("Version 0.3.0", "Check for
> updates", "Update available: X" + "Open release page", up-to-date /
> failure captions) and a popover "Update available" row; 7 new keys × 9
> locales; README/uk mention it. Live: installed app shows "Версія 0.3.0"
> and "У вас остання версія" after the check (v0.3.0 is latest). Sparkle
> deferred until Developer ID or real users (D29).

## Verification snapshot (2026-12-28)

### Python MVP (Phase 1)

| Check | Command | Result |
|---|---|---|
| Environment | `mvp/.venv` (Python 3.14) | ✅ all extras, `requirements.lock` (85 packages) |
| Config/environment | `.venv/bin/python -m s2st --config config.example.yaml --check` | ✅ fully green (BlackHole, Silero, Whisper, Argos pairs, Piper voices) |
| Tests | `.venv/bin/python -m pytest -q` | ✅ **53 passed** |
| Live run | `python -m s2st --run` on YouTube | ✅ translation heard, pause **3 s**, "tail" **4 s** |

### Native stage (Phase 2)

| Check | Command | Result |
|---|---|---|
| Build | `native: swift build` | ✅ Build complete (`S2STCore` + `s2st`) |
| Tests | `native: swift test` | ✅ **54 passed** (config, `LanguageTracker`, resampler, WAV, translation, TTS, mixer, Piper, S2S, TinyASR) |
| MVP config | `s2st check-config mvp/config.example.yaml` | ✅ valid, values match |
| STT | `s2st stt --file mvp/smoke_capture.wav --model small` | ✅ language `ru`, text correct; 1.04 s on a 10 s file |
| STT latency | 2 s phrases, warm | ✅ **0.44 s** (`small`), en 0.56, de 0.54, uk 0.65; 1.0 s threshold not exceeded |
| Apple translation | `s2st translate --source en --target ru` | ✅ "The weather is nice today…" → «Сегодня хорошая погода…» (0.093–0.182 s) |
| Pairs/statuses | `s2st languages` | ✅ 19 base languages; en→ru, ru→en installed; de→ru — "pack not downloaded" (before any request) |
| Chunking | long text > 800 chars | ✅ 12 sentences → translated in 0.670 s |
| TTS (AVSpeech) | `s2st say --language ru/uk` | ✅ ru 2.89 s audio in 0.85 s; round-trip STT recognizes the text (ru, uk) |
| TTS auto-speed | `--target-duration 1.2` | ✅ 2.89 s → 1.58 s (rate clamp 0.65) |
| VAD (FluidAudio Silero) | `s2st vad --file mvp/smoke_capture.wav` | ✅ 5 phrases from 10 s, 2.0 s cap (D14) |
| Native pipeline | `s2st run --config …` on en.wav | ✅ en → VAD → WhisperKit → Apple Translate → AVSpeech: «Давай прогуляемся в парке.» (♪ 1.37 s) |
| App | `native/scripts/build_app.sh` | ✅ builds (11 MB, LSUIElement), signed with `S2ST Self-Signed` (TCC survives rebuilds), 9 `.lproj` |
| GUI acceptance | live run | ✅ translation on video, ⌥⌘T hotkey, auto-switch to headphones on system output change |
| Voice/packs | `resolveVoice`, `packStatuses`, `TranslationHostView` | ✅ code built; live system dialog — P02_07 |
| End-to-end latency | `s2st run` + `s2st play` | ✅ processing 1.83/1.05/0.94 s + VAD ≈0.4 s = **1.4–2.4 s** (target 1.5–3 s) |
| No Python/Ollama | `otool -L`, `strings`, child processes | ✅ clean |
| Global tap self-capture | repeat run | ✅ fixed: own PID excluded (previously the translation recognized itself) |
| Language detection | ru/en/de/uk | ✅ all correct |
| Capture (global tap) | `s2st capture --seconds 10` | ✅ 160000 samples, rms 0.037, peak 0.255, STT text correct |
| Per-app capture | `s2st capture --pid <pid>` | ✅ rms 0.037, text correct (`isExclusive=false`!) |
| ScreenCaptureKit capture | `--source sckit` | ✅ 3 s, STT text correct |
| App list | `s2st list-apps` + test player | ✅ playing process visible |
| No permission | `s2st capture ...` | ✅ clear error + deep-link, no crash |
| Piper TTS (native) | `s2st say --engine piper` | ✅ ru 3.20 s audio in 0.377 s (8.5× realtime), round-trip STT recognizes the text; `engine.tts: piper` in the app config |
| Piper auto-speed | `--target-duration 3.0` | ✅ natural 4.86 s → 3.77 s (clamp floor 0.7); only-accelerate, no slowdown branch |
| Pipeline tail | live run, stop the video | ✅ 23 s → 4–5 s (`PhraseMailbox`, latest-only) |
| Git | — | ✅ initialized 2026-12-27 for publication |

Known environment note: the system default output is the aggregate
`S2STrabslator Multi-Output`, and the AirPods are off → `afplay` fails
(-10875). The test player `s2st play --device "MacBook Pro Speakers"`
plays to an explicit device without changing system settings.

## Fixes

- **2026-12-29 — direct mode "silence" was not a bug** (diagnosed live):
  with `target: ru` and Russian input, Gemini Live Translate correctly
  returns digital silence (`first bytes [00 00 …]`, `inRms=0.0`) because
  `echoTargetLanguage: false` — input already in the target language is
  not parroted. A/B proof: same file, `target: uk` → real speech
  (channel ≈ −0.39). Debug RMS logging added to `GeminiLiveStream`
  (`inRms`/`rms`) and `Pipeline.onAudio` (every 20 chunks); new
  `MonoResamplerTests.pcmBuffer24k` and `KeychainTests` roundtrip.
  Keychain prompts: the app's designated requirement is stable
  (self-signed cert), so "Always Allow" sticks for it; the ad-hoc
  `s2st` CLI got a fresh cdhash per build — `scripts/sign_cli.sh`
  now signs it with the same identity so both share one requirement.
- **2026-12-29 — mode switch needed a manual restart** (reported live):
  `Pipeline.stop()` early-returned when `running == false`, i.e. while
  `start()` was still awaiting VAD/STT model loads, so a mode change
  mid-startup left a zombie pipeline running with the old config next
  to the new one. Fixed: `stop()` always records `stopRequested` and
  cleans up partial state; `start()` gates on it after every await and
  throws `PipelineError.cancelled`; `AppState` stores the start Task
  and cancels it in `stopPipeline()`, and ignores stale start results
  via a `pipeline === pipe` identity check. `swift test` 55 passed,
  app rebuilt (PID 64857).

## Backlog — agreed next steps

1. **P02_07 live GUI acceptance** — ✅ passed (permission granted,
   onboarding, translation on video, ⌥⌘T hotkey, translation/voice
   settings).
2. **P03_05_piper_tts_native** — ✅ implemented and accepted live
   2026-12-27 (Piper as an alternative engine, `engine.tts: piper`,
   denis-medium voice, auto-speed verified — clamp floor 0.7, see the
   plan). Remaining: dependency bundling for distribution.
3. **P03_06_voice_downloads** — ✅ implemented and verified 2026-12-28:
   Settings → Languages → "Голос Piper" lists the 193-voice catalog
   (huggingface.co/rhasspy/piper-voices) with a Download button, a
   language filter (`Язык голосов`: default = the translation language,
   any language, or "Все языки (193)") and a `Прослушать голос` preview
   button (Piper and system voices). A downloaded voice is selected
   automatically when it matches the target language. Live check:
   `ru_RU-irina-medium` (63 MB + json) downloaded with progress, preview
   synthesized 47 357 samples, spoken by the pipeline, then removed and
   `target.voice` restored. 35 tests pass (5 new).
4. **P03_07_direct_s2s** — ✅ done + live-verified 2026-12-28.
   Stage 0 ✅ G0 PASS; Stage 1 ❌ G1 FAIL (SeamlessM4T v2: MPS loops,
   CPU RTF 3.4×) → local track closed; Stage 3 ✅ Gemini Live
   Translate: `engine.mode: direct`, Keychain key + guided setup in
   Settings (Validate → «Ключ робочий»), `s2st s2s` probe, live
   check ru→uk 10 s phrase → 8.25 s speech, en→uk 7 s → 5.75 s,
   pipeline 2.5–3.0 s/phrase; direct mode switched to one continuous
   `GeminiLiveStream` session (no 2 s fragments). 54 native + 53 MVP tests green.
   Cascade stays the default.
5. **P03_08_tinyasr_stt** — ✅ done 2026-12-28. G0 PASS (builds in
   14 s), G1 PASS: WER ru 0.00% / uk 5.45% / en 1.85% (WhisperKit
   small 3.70/7.27/0.00, turbo 1.85/5.45/1.85), 0.080 s per phrase
   vs 0.36 s small / 1.73 s turbo, load 0.12 s vs 52–241 s, LID 23/23
   via tinylid. Integrated: `CTinyASR` + `TinyASRSTT`, `engine.stt:
   tinyasr` (default whisperkit), in-app model download, CLI
   `s2st stt --engine tinyasr`, Settings UI. GPL-3.0-or-later noted
   in THIRD_PARTY_LICENSES. 54 native + 53 MVP tests green.
6. Phase 3 (rest) — on demand: model download progress, enhanced
   voices, source-app selection, etc.
7. **P04_01_voice_setup_wizard** — ✅ done 2026-12-30 (live Apply of all
   three modes verified):
   voice/output setup wizard launchable at any time from Settings,
   popover and onboarding; all three output modes with pluses/minuses
   and the cloud privacy warning; Apply writes `engine.mode`,
   `engine.tts`, `target.voice` and restarts a running pipeline.
8. **P04_02_readme_voice_modes** — ✅ done 2026-12-30:
   README (en/uk) table of all output modes, "cloud = most convenient,
   needs a key, not anonymous — all captured audio goes to the cloud";
   honest positioning vs Sokuji / Hermes Live Translator / Fraze /
   RTranslator / Luna Translator; limitations; download link first.
9. **P04_03_distribution_without_notarization** — 🔄 implemented
   2026-12-30 (D19; v0.3.0 published 2026-12-30, clean-Mac check pending): Apple Developer ID deferred; GitHub Releases via
   CI on a tag, ad-hoc signing, README Gatekeeper steps
   (`right-click → Open`, `xattr -dr com.apple.quarantine`), checksum,
   clean-Mac checklist, CHANGELOG.
10. **P04_04_fast_first_run** — ✅ done 2026-12-30 (D21; onboarding live
    pass done: both presets, 39 MB TinyASR download in 11.2 s, Done fix): fast-start
    preset for new installs (TinyASR + system voice, ~39 MB); WhisperKit
    + Piper = "Best quality"; sizes and progress in onboarding/wizard.
11. **P04_05_launch_kit** — ✅ done 2026-12-30 (demo video on YouTube;
    repo metadata + Discussions applied after owner OK): demo video with sound,
    GIF, before/after audio samples, social preview, repo metadata,
    topics, discussions, issue templates, CONTRIBUTING, CHANGELOG,
    launch drafts (Show HN / Product Hunt / Reddit / awesome lists / X;
    own words, no posting without the user's explicit approval).
12. **P04_06_platform_strategy** — ✅ done 2026-12-30 (D22): no Rust
    rewrite now; macOS-only; demand gate (≥ 300–500 stars + ≥ 5
    independent Windows/Linux requests) then iOS (Swift) first; Rust
    core + shells only after the gate and a CPU latency spike.
    Platform demand counter — requests: 0, stars: 0 (checked
    2026-12-30). Re-check monthly:
    `gh repo view nudykw/S2STranslator --json stargazerCount` and
    `gh issue list --label platform-request --state all`; update this
    line when the numbers change. README (en/uk) links the platform
    request template; no code/Package.swift changes were made.

## Phase state

| Phase | Status |
|---|---|
| P00 — research + scaffold | ✅ done |
| P01 — Python MVP | ✅ done (P01_01–P01_08), accepted |
| P02 — native stage | ✅ accepted (P02_01–P02_07) |
| P03 — improvements | ⏳ on demand (P03_05 ✅, P03_06 ✅, P03_07 ✅, P03_08 ✅) |
| P04 — product improvement | 🔄 P04_01 ✅, P04_02 ✅, P04_04 ✅, P04_05 ✅, P04_06 ✅; P04_03 🔄 — v0.3.0 published (CI-built zip + sha256), clean-Mac check pending |

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
