# Phase 4: Product improvement (distribution, onboarding, launch)

> **Status: ⏳ planned 2026-12-30 — agreed with the user after the
> popularity review.** No code changes yet. The plans in this phase turn
> S2STranslator from a working macOS app into a product a stranger can
> discover, download, install without a paid Apple Developer account,
> hear a translated voice within a minute, and understand exactly what
> leaves the Mac and what does not.

## Goal

Close the product-to-user gap identified on 2026-12-30:

1. **Voice setup wizard, available at any time** — every speech-output
   mode (system voice, Piper neural voice, cloud direct
   speech-to-speech) described with its pros, cons and privacy terms,
   switchable without hunting through Settings.
2. **Truthful README** — all output modes in one table; cloud voice is
   the most convenient but needs an API key and is **not anonymous:
   everything the app hears goes to the cloud**. Honest positioning
   against the existing 2026 tools and explicit limitations.
3. **Distribution without notarization** (Apple Developer ID deferred
   by the user, D19) — a download a stranger can use, with documented
   Gatekeeper steps.
4. **Fast first run** — a new install speaks a translation quickly
   (TinyASR + system voice preset, D21) instead of forcing the heaviest
   WhisperKit + Piper download first.
5. **Launch kit** — demo video/GIF/audio samples, repository metadata,
   issue templates, launch playbook (Show HN, Product Hunt, Reddit,
   awesome lists, X).
6. **Platform strategy** — no cross-platform Rust rewrite now; demand
   gate, then iOS (Swift) first; Rust core + shells only after the gate
   (D22).

## Dependencies

Phase 2 (native stage) accepted; Phase 3 (P03_05–P03_08) done.

## Constraints and user decisions (2026-12-30)

* **Apple Developer ID / notarization is not done now** — the
  distribution plan must work without it (D19).
* **A voice setup wizard** must be launchable at any time and describe
  the pluses and minuses of each output mode (D20).
* **README** must list every output mode and state that the cloud voice
  is the most convenient but requires a key and is not anonymous: all
  captured audio goes to the cloud (D20). The project agrees with the
  rest of the popularity review: honest positioning, demo, fast first
  run, no Rust rewrite at this stage.
* The hard publishing rule from `AGENTS.md` stays: no `git push`,
  no GitHub release and no public post without the user's explicit
  confirmation.

## Subtasks

| Plan | Description | Status |
|---|---|---|
| [P04_01_voice_setup_wizard](P04_01_voice_setup_wizard.md) | Voice/output setup wizard, launchable at any time; all modes with pros/cons/privacy | ✅ |
| [P04_02_readme_voice_modes](P04_02_readme_voice_modes.md) | README (en/uk): all voice modes, cloud = convenient + key + not anonymous; honest positioning | ✅ |
| [P04_03_distribution_without_notarization](P04_03_distribution_without_notarization.md) | Download without Apple Developer ID: releases, Gatekeeper steps, CI release, clean-Mac checklist | 🔄 implemented, tag push + clean-Mac check pending |
| [P04_04_fast_first_run](P04_04_fast_first_run.md) | Fast first run: TinyASR + system voice preset, sizes/progress, Whisper/Piper as upgrade | ✅ |
| [P04_05_launch_kit](P04_05_launch_kit.md) | Demo video/GIF/audio samples, repo metadata, issue templates, launch playbook | ✅ |
| [P04_06_platform_strategy](P04_06_platform_strategy.md) | Cross-platform decision: no Rust rewrite now; demand gate; iOS first | ✅ |
| [P04_07_update_check](P04_07_update_check.md) | Lightweight update check (GitHub Releases, no Sparkle — D29) | ✅ |

Execution order: alphabetical (`P04_01` → `P04_06`). P04_01 can be
implemented before P04_02, but the two share the exact wording of the
voice-mode descriptions — write that copy once and reuse it in the
wizard and the README.

## Phase acceptance criteria

1. All six plans are either ✅ done or explicitly deferred by the user
   with a recorded reason.
2. A stranger can download the latest release, bypass Gatekeeper
   following the README, grant permissions, and hear a translated
   voice; the app has a wizard to change the output mode at any time.
3. The README lists all output modes and the cloud privacy warning; it
   no longer claims that no comparable open-source tool exists.
4. `swift test` and the live checks of each task pass; no regression in
   the existing cascade/direct modes.
5. All new UI strings exist in the 9 locales of
   `native/App/Resources/Localizable.xcstrings`.

## Testing

Each task defines its own tests. At phase level: `swift test` in
`native/`, MVP `pytest` untouched (no MVP changes planned), the app
builds via `native/scripts/build_app.sh`, and a live smoke of all three
output modes (system voice, Piper, cloud direct) after every change
that touches `AppState`/`Config`/`SettingsView`.

---

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [Current status](status_current.md)
* [README](../README.md)
