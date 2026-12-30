# P04_05: Launch kit — demo, repository metadata, playbook

> **Status: ✅ done 2026-12-30** (owner approved the metadata edits the
> same day). Assets (incl. the 46 s demo video, uploaded to YouTube),
> templates, drafts and repository metadata are in place; nothing was
> posted/pushed/released beyond the metadata edit. Remaining manual bit:
> upload `docs/social-preview.png` in Settings → General → Social preview
> (not possible through the GitHub API).

## Goal

Have everything ready so that when a stranger lands on the repo they
can understand the product in 10 seconds (see P04_02), try it in a
minute (P04_03/P04_04), and so that the launch can be executed once
the user approves: demo video, GIF, audio samples, repository metadata,
templates, and a drafted playbook for Show HN, Product Hunt, Reddit,
awesome lists and X.

## Inputs

* `README.md` / `README.uk.md` + `docs/screenshots/` (existing
  screenshots).
* GitHub releases `v0.1.0` / `v0.2.0` (download counts, notes).
* 2026 launch research: Show HN guidelines (`showhn.html`), HN
  "own words" note, Product Hunt/Reddit caveats (r/opensource AI-built
  ban), examples (StableBar: 5 posts in 9 days across communities →
  first stars; month.bar Show HN checklist; GlassFlow Show HN advice).
* `plans/P04_01`–`P04_04` (wizard, README, distribution, fast first
  run must be done before the launch).
* `AGENTS.md` hard publishing rule.

## Deliverables

### 1. Demo assets

* **Video, 40–60 s, with sound** (YouTube unlisted/public + linked from
  README; also attach a copy as a release asset or `docs/demo/` if
  size permits): an English lecture/YouTube video plays → Start (⌥⌘T)
  → the original is muted, a Russian (and a second clip: Ukrainian)
  voice reads the translation ~2 s behind; show the menu-bar popover,
  the mode wizard, and a short note on-screen "on-device, no cloud
  key" (and separately the cloud mode if shown).
  **Recording method (D27):** a silent screen capture
  (`screencapture -v`, or a small ScreenCaptureKit script) plus a
  separate audio track **rendered by the pipeline itself** (feed the
  source wav through `s2st run`/`s2st say` to a WAV file), muxed with
  `ffmpeg`. No virtual audio driver and no system-audio recording
  permission is involved.
* **Animated GIF, 10–15 s, silent** for the README top (screen
  capture of the popover/transcript while it speaks), small enough for
  GitHub (< 10 MB).
* **Before/after audio samples** (`docs/demo/input-en.wav`,
  `output-ru.wav`, `output-uk.wav`, short phrases) linked from README so
  someone can hear quality without installing.
* **Social preview** image 1280×640 (`docs/social-preview.png`) and
  repository "Website" field (point to the README anchor or a
  one-screen page; a full site is optional/out of scope).
* Keep the existing `docs/screenshots/*.png` (en/uk) up to date with
  the wizard/onboarding changes from P04_01/P04_04.

### 2. Repository metadata and hygiene

* About/description: e.g. "Real-time speech-to-speech translation for
  any macOS app — local-first, no virtual audio driver, menu-bar app".
* Topics: `macos`, `swiftui`, `speech-to-speech`, `translation`,
  `on-device`, `local-first`, `menubar-app`, `apple-silicon`,
  `whisper`, `piper`, `tinyasr`, `core-audio`.
* Enable GitHub Discussions; add issue templates:
  * bug report: macOS version, chip (Apple Silicon model), app version,
    output mode (system/Piper/cloud), source app, steps, logs;
  * feature request;
  * platform request (feeds the D22 demand gate);
  * security contact (or SECURITY.md).
* `CONTRIBUTING.md` (build, tests, plan rules, skill pointers, PR
  expectations, "code English only", localization rule).
* `CHANGELOG.md` (0.1.0, 0.2.0 history + format for future versions;
  linked to P04_03).
* Check `.gitignore`, license/third-party notices shown on the repo.

### 3. Launch playbook (drafts only — nothing posted without approval)

**Drafts are facts + structure only (D27)** — the user writes the final
wording (HN asks authors not to post generated text) and posts it.

Order (each spaced by days; only one major HN post per significant
release):

* **Show HN** — title e.g. `Show HN: S2STranslator – hear any macOS app
  translated out loud, on-device`. Per the 2026 HN rules: something
  people can run without signups; author present all day; write the
  post and every reply **in your own words** (HN now asks not to post
  generated text/AI-edited comments); no asking for upvotes/comments;
  the AI-agent-built origin may be mentioned honestly as process, not
  as the pitch; best window: weekday morning US Eastern; first comment
  with technical details (Core Audio Taps per-app capture, WhisperKit /
  TinyASR, Apple Translation, Piper / AVSpeech, latency numbers 1.5–3 s,
  what leaves the Mac). Do not repost the same thing; a second Show HN
  only for a significant overhaul.
* **Product Hunt** — separate day; category macOS / menu bar apps;
  gallery images/GIF; be present for comments.
* **Reddit** — r/macapps, r/SwiftUI, r/LocalLLaMA, r/TranslationStudies
  and Ukrainian/Russian-speaking communities (DOU, dev.ua, thematic
  Telegram channels). Read each subreddit's rules first; **skip
  r/opensource** (reported ban on AI-built projects, Oct 2026). Do not
  spam the same text; tailor the post per community.
* **Awesome lists** — awesome-macos-menu-bar apps, awesome-local-ai,
  awesome-speech, awesome-macos (PRs with a one-line description).
* **X/Twitter** — short thread with the GIF/video, link to releases.
* **Follow-up content candidates** — after a first wave, finish
  P03_03 (file mode) and P03_04 (subtitles SRT/VTT): "translate and
  subtitle a video file locally" is highly searchable in search
  engines and is the natural second story.
* **Measure** — release download counts, GitHub stars/forks, issues,
  referrers (GitHub Insights); no in-app analytics (privacy is a
  selling point).

## Implementation steps

- [x] `docs/demo/input-en.wav` (macOS `say`, English source) +
  `docs/demo/output-ru.wav` / `output-uk.wav` rendered by the app's own
  Piper TTS (`s2st say --engine piper`), 4.2 s each; `docs/demo/demo.gif`
  (12 s, 109 KB, slideshow from the real README screenshots — the
  screen-capture GIF stays a follow-up); `docs/social-preview.png`
  1280×640.
- [x] Recorded `docs/demo/demo.mp4` (46 s, 1280×720, H.264+AAC, 885 KB):
  3 s title card + 24 s live run (English `say` audio played, menu-bar
  popover transcribes/translates on-device via TinyASR → Apple
  Translation → Piper, captured with `screencapture -v` over a neutral
  backdrop, no private windows) + 19 s voice setup wizard (cards →
  configure → summary) next to Settings; audio track = English source +
  the three Russian phrases rendered by the pipeline (`s2st say
  --engine piper`), placed at the log timestamps of the live run
  (D27, no system-audio recording). Linked from README/README.uk; uploaded
  to YouTube as Unlisted: https://youtu.be/KyoedkkuXUk.
- [x] README.md / README.uk.md: demo GIF at the top, before/after audio
  sample links in Screenshots; the placeholder line was replaced
  (existing screenshots kept).
- [x] Files added: `CONTRIBUTING.md`, `SECURITY.md`, `.github/ISSUE_TEMPLATE/
  {config,bug_report,feature_request,platform_request}.yml`
  (`CHANGELOG.md` came with P04_03).
- [x] Applied repository metadata after the owner's OK (D27):
  `gh repo edit` — description, homepage, 12 topics (macos, swiftui,
  speech-to-speech, translation, on-device, local-first, menubar-app,
  apple-silicon, whisper, piper, tinyasr, core-audio); Discussions
  enabled via GraphQL `updateRepository(hasDiscussionsEnabled: true)`.
  Only the social preview upload stays manual (Settings → General →
  Social preview → `docs/social-preview.png`; no API for it).
- [x] Drafts in `docs/launch/`: `README.md` (index), `show-hn.md`,
  `product-hunt.md`, `reddit.md`, `x-thread.md` — facts + skeleton only
  (D27); the owner writes/posts the final wording.
- [x] `docs/launch/prelaunch-checklist.md` (release published, clean-Mac
  download, checksum, fast first run, wizard, links, metadata, templates,
  video, no secrets).
- [ ] **Pending owner:** after the owner approves and posts, record the
  results in this plan and `docs/launch/`; follow-up posts around
  P03_03/P03_04.

**Ordering (D27):** P04_05 runs after P04_01/P04_03/P04_04 (the demo
and screenshots must show the wizard and the fast-start onboarding);
only the non-screen parts (CHANGELOG, CONTRIBUTING, issue templates,
launch skeletons) may start earlier.

## Created / changed files

* New: `docs/demo/*` (video/gif/audio/social preview),
  `docs/launch/*.md`, `CONTRIBUTING.md`, `CHANGELOG.md`,
  `.github/ISSUE_TEMPLATE/*`, `SECURITY.md` (optional).
* Changed: `README.md`, `README.uk.md` (demo/social preview links),
  GitHub repo settings (via `gh` after approval), `plans/status_current.md`.

## Tests

* Visual/functional check: README renders correctly on GitHub (images
  load, video link works, tables render); GIF < 10 MB; audio samples
  play; all links resolve.
* Dry-run checklist: fresh browser → release → install (P04_03) →
  fast first run (P04_04) → wizard (P04_01), record the times.
* `gh repo view` shows description/topics; issue templates render in
  the new-issue chooser.

### State recorded 2026-12-30

Done in the repository (files only): audio samples, GIF, social preview,
README GIF/audio links, `CONTRIBUTING.md`, `SECURITY.md`, issue templates
(valid YAML), launch skeletons and the pre-launch checklist.

Pending owner actions (D27): record the demo video; apply the metadata
(`gh repo edit` + Discussions + social preview upload, commands prepared
in `docs/launch/repo-metadata.md`); the pre-launch checklist items that
need a published release and a clean Mac.

## Acceptance criteria

1. Demo video (with sound, 40–60 s), GIF (< 10 MB), before/after audio
   samples and social preview exist and are linked from README.
2. Repository description, topics, website, Discussions, CHANGELOG,
   CONTRIBUTING and issue templates (incl. platform request) are in
   place.
3. Launch drafts for Show HN, Product Hunt, Reddit and X exist in
   `docs/launch/`, following the 2026 rules (tryable, own words, no
   vote asks, skip r/opensource).
4. Nothing is posted, pushed or released before the user's explicit
   confirmation; results of the actual launch are recorded here once
   it happens.
5. The pre-launch checklist is completed (fresh install → hear
   translation within ~1 min).
6. Demo video audio comes from the pipeline-rendered track, not a
   system-audio recording (D27); `docs/launch/` holds facts/skeleton
   only (user writes the final wording); metadata edits went through
   the user's approval.

## Git

Not pushed and nothing posted without the user's explicit confirmation
(`AGENTS.md`). Publishing the release/posts is a separate user action.

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_02 README voice modes](P04_02_readme_voice_modes.md)
* [P04_03 Distribution](P04_03_distribution_without_notarization.md)
* [P04_04 Fast first run](P04_04_fast_first_run.md)
