# Pre-launch verification checklist

Run before posting anywhere (owner does the live parts).

- [x] `v0.3.0` tag pushed (2026-12-30), release workflow green (after
      selecting Xcode 26), draft release reviewed and **published**.
- [ ] Download the published zip on a clean Mac (no Xcode, no Homebrew):
      unzip → Gatekeeper bypass per README → app launches, menu-bar icon
      appears, onboarding runs, permissions granted, first translation
      heard.
- [ ] `.sha256` verified (`shasum -a 256 -c S2STranslator-0.3.0.zip.sha256`).
- [ ] Fast first run measured (Next on the chooser → first spoken phrase
      ≤ 60 s with the translation pack installed) — recorded in
      `plans/P04_04_fast_first_run.md`.
- [ ] Voice setup wizard opened from Settings and the popover; all three
      modes applied live; cloud consent + key validation works.
- [ ] README (EN/UK) links resolve: download, Gatekeeper, demo GIF, audio
      samples, screenshots, comparison table.
- [x] Repository metadata applied (`repo-metadata.md`): description,
      homepage, 12 topics and Discussions are set (2026-12-30); upload
      `docs/social-preview.png` in Settings → General → Social preview
      (manual, no API).
- [ ] Issue templates render in the new-issue chooser (bug / feature /
      platform request) and the security link works.
- [x] Demo video recorded (silent screen capture + pipeline-rendered audio,
      D27): `docs/demo/demo.mp4`, uploaded to YouTube (Unlisted):
      https://youtu.be/nFNmHwBXet0, linked from README; GIF and audio samples present.
- [ ] No secrets or private recordings in the repository; `git status`
      clean; no `*.p12`/`*.pem`/keychain files committed.
