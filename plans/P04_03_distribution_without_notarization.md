# P04_03: Distribution without Apple Developer ID (notarization deferred)

> **Status: 🔄 mostly done 2026-12-30 — only the clean-Mac checklist is
> left (needs a clean macOS machine).** `v0.3.0` tag pushed; the CI
> release workflow built the app on a macOS arm64 runner (after selecting
> Xcode 26 — the default 16.4 SDK lacked the macOS 26 Translation APIs),
> ad-hoc signed, zipped and created the draft; the owner published it:
> `S2STranslator-0.3.0.zip` + `.sha256` are live on GitHub Releases and
> `releases/latest` points to v0.3.0.

## Goal

A stranger can download the latest release, get past Gatekeeper with
instructions in the README, launch the app, grant permissions and hear
a translated voice — **without** paying for or waiting on an Apple
Developer ID. Build the release artifact reproducibly from a git tag
in CI, document exactly what Gatekeeper will say and what to do, and
keep a clean path to notarization for later.

## Inputs

* `native/scripts/build_app.sh` — Release build (`CONFIG=Release`),
  dependency bundling (`libonnxruntime`, `libespeak-ng`, `libpcaudio`,
  `espeak-ng-data`) and the local self-signed signing step.
* `native/App/project.yml` / `native/App/Info.plist` —
  `CFBundleShortVersionString` 0.2.0 / `CFBundleVersion` 2,
  `LSUIElement`, deployment target macOS 15.
* `native/scripts/fetch_onnxruntime.sh`, `fetch_tinyasr.sh` — vendor
  downloads needed on the CI runner.
* GitHub Releases `v0.1.0`, `v0.2.0` — current assets and notes.
* `README.md` Install section (build-from-source only) and missing
  download link (fixed jointly with P04_02).
* `plans/0000_main.md` — D11 ("signed + notarized" — the notarization
  part is superseded by D19), D19.

## Constraints

* **No Apple Developer ID now** (D19, 2026-12-30): do not sign with a
  Developer ID and do not submit to `notarytool`; the notarization
  step is a future placeholder only.
* No `git push`, tag or `gh release create` without the user's explicit
  confirmation (`AGENTS.md` publishing rule).
* The local `S2ST Self-Signed` keychain identity stays for **local
  development** (it keeps TCC permission stable across rebuilds,
  `build_app.sh`), but a release built on a CI runner must not depend
  on that keychain.

## Design

### Release artifact

* Build on a macOS arm64 GitHub Actions runner on a `v*` tag:
  `xcodegen`, `espeak-ng` + `pcaudiolib` via Homebrew, fetch ONNX
  Runtime + TinyASR vendor artifacts, then `CONFIG=Release
  native/scripts/build_app.sh` (remove the `open "$DEST"` side effect
  or make it optional with an env flag), bundle libraries, sign
  **ad-hoc** (`codesign --force --deep --sign -`) so the app is at
  least internally valid, zip with
  `ditto -c -k --keepParent S2STranslator.app S2STranslator-<ver>.zip`,
  `shasum -a 256`.
* Attach the zip + `.sha256` to a **draft** GitHub Release; release
  notes from `CHANGELOG.md` (new file; add it in P04_05) plus the
  Gatekeeper instructions. The workflow never publishes: the tag push
  and the publish click are the user's explicit actions (D25, AGENTS.md
  publishing rule).
* Plus a `ci.yml` workflow (D25): on push/PR run `swift test` and an
  unsigned Release build of `build_app.sh` (with cached Homebrew/vendor
  downloads), so the release path is verified before a tag exists.
* Version bump procedure: `project.yml` + `Info.plist`
  (`CFBundleShortVersionString`, `CFBundleVersion`), tag `v<ver>`; the
  workflow fails when the tag does not match `CFBundleShortVersionString`
  (D25). The first CI-built release is **0.3.0 (build 3)** (D25); the
  existing v0.1.0 / v0.2.0 assets (local self-signed builds) stay as
  published, with a note in the 0.3.0 notes that earlier zips may not
  launch on another Mac.

### Ad-hoc signing consequence to document (D25)

Without a Developer ID the app is ad-hoc signed, so its cdhash changes
on every build: after each update macOS asks for Screen & System Audio
permission again and may ask for Keychain access to the stored Gemini
key again (`build_app.sh` comment on TCC, `APIKeyStore` sharing access
via the signing identity). There is no mitigation short of a Developer
ID (D19) — the README/README.uk and the release notes must say plainly:
*"after an update, grant the permissions again; re-enter the Gemini key
if the app asks"*.

### What the user sees on a fresh Mac (document this exactly)

Because the app is ad-hoc signed and downloaded in a browser zip,
macOS 15+ quarantine will show "Apple could not verify 'S2STranslator'
is free of malware" (or "…not opened because it is from an unidentified
developer"). README must give the two working paths:

1. Right-click (Control-click) the app → **Open** → confirm **Open**;
2. or in Terminal:
   `xattr -dr com.apple.quarantine /Applications/S2STranslator.app`
   (after moving it to Applications), then open normally.

Also verify the checksum:
`shasum -a 256 -c S2STranslator-<ver>.zip.sha256`.

Document the Security & Privacy caveat ("Open Anyway" in System
Settings → Privacy & Security may be required on macOS 15/26) and that
the app needs **Screen Recording & System Audio** permission (two
lists on macOS 26 — see onboarding).

### Clean-Mac checklist

Run on a fresh macOS 15+ / 26 Apple Silicon account (no Xcode, no
Homebrew, no keychain identity, not the build machine):

1. Safari → GitHub Releases → download zip → unzip.
2. Double-click → record the exact Gatekeeper dialog and the working
   bypass path.
3. Move to `/Applications`, run the `xattr` command, launch; confirm
   the menu-bar icon appears, onboarding runs, permission screens link
   correctly, no missing dylib (`otool -L` equivalent on the bundle;
   the app should not require `/opt/homebrew`).
4. First translation works (use the P04_04 fast-start preset).
5. Record macOS version, chip and results in this plan.

### Later (not now)

* Apple Developer ID → `codesign --options runtime` + `notarytool
  submit` + `stapler staple`; replace the ad-hoc step in the workflow.
* Homebrew cask (`brew install --cask s2sttranslator`) — defer until
  notarized (or document that it still needs the Gatekeeper bypass).

## Implementation steps

- [x] Added `.github/workflows/release.yml` (tag `v*` → validate the
  tag against `Info.plist` `CFBundleShortVersionString` → build on
  `macos-15` (arm64) → bundle → ad-hoc sign → strip-check `otool -L` →
  zip + `.sha256` → notes from the `CHANGELOG.md` section + install
  steps → **draft** release).
- [x] Added `.github/workflows/ci.yml` (`swift test` + ad-hoc Release
  build of the app on push/PR, Homebrew/Cargo caches, `otool -L` check
  for Homebrew dependencies — D25).
- [x] Made `build_app.sh` CI-friendly: `DEST=`, `OPEN_APP=0` (no
  pkill/copy to /Applications/open), `SIGN_MODE=adhoc` (codesign
  `--sign -`), and the script now propagates an `xcodebuild` failure
  instead of swallowing it through `grep`; `fetch_tinyasr.sh` honours
  `SKIP_MODELS=1` for CI (library + headers only).
- [x] Added `CHANGELOG.md` (0.1.0, 0.2.0, 0.3.0 sections + version-bump
  checklist); bumped `project.yml` and regenerated `Info.plist` to
  **0.3.0 (build 3)**.
- [x] README/README.uk: download link (P04_02), Gatekeeper bypass,
  `.sha256` check and the after-update permissions / Gemini-key
  re-entry note (D25).
- [ ] **Pending gate:** clean-Mac test (needs a clean macOS ship +
  a published release; cannot be done on the build machine) — record
  exact dialogs/commands in this plan.
- [x] Deferred notarization (Developer ID) steps documented below under
  "Later (not now)" as the placeholder; deliberately not implemented
  (D19).

## Created / changed files

* New: `.github/workflows/release.yml`, `.github/workflows/ci.yml`,
  `CHANGELOG.md`,
  `plans/P04_03_distribution_without_notarization.md` (this file).
* Changed: `native/scripts/build_app.sh` (CI flags),
  `README.md`, `README.uk.md` (download + Gatekeeper — with P04_02),
  `native/App/project.yml` / `Info.plist` on version bumps, `plans/
  status_current.md`.

## Tests

* Dry-run the workflow manually on a branch/tag (with user approval
  before pushing); inspect the artifact: `codesign -dv
  --verbose=2 S2STranslator.app`, `spctl -a -vv
  S2STranslator.app` (expected: rejected / unidentified developer —
  document it), `otool -L` shows only `@rpath`/system libs, all
  bundled dylibs + `espeak-ng-data` present.
* Clean-Mac checklist above (gate).
* After the user approves publishing: download the release from GitHub
  in a fresh browser profile and follow the README verbatim.

### DMG asset added 2026-12-30 (after the first release)

`release.yml` now also builds `S2STranslator-<ver>.dmg` (`hdiutil create
-srcfolder <staging with S2STranslator.app + Applications symlink>
-format UDZO -fs HFS+`, then `hdiutil verify`) and its `.sha256`, and
attaches both to the draft release; the release-notes install block and
README/README.uk mention the dmg (drag to Applications) next to the zip.
Backfilled for the already-published v0.3.0: downloaded the published
zip → verified its `.sha256` → built the same dmg locally (32 MB,
`hdiutil verify` VALID, `shasum` `dae1cd1f…`) → uploaded
`S2STranslator-0.3.0.dmg` + `.dmg.sha256` to the release. `hdiutil`
prints deprecation warnings on macOS 26 but keeps working.

### Local Release-path check recorded 2026-12-30

Ran the CI branch of the script on this Mac:

```
CONFIG=Release DERIVED=/tmp/s2st-dd-rel OPEN_APP=0 SIGN_MODE=adhoc \
  DEST=/tmp/s2st-dist/S2STranslator.app ./native/scripts/build_app.sh
```

* `codesign -dv`: `flags=0x2(adhoc)`, `Signature=adhoc`, identifier
  `local.s2st.translator`, arm64 bundle, version **0.3.0** / build **3**,
  9 `.lproj`.
* `otool -L` on the host binary: only `/usr/lib/*`, `/System/...` and
  `@rpath/libespeak-ng.1.dylib`, `@rpath/libonnxruntime.1.dylib` — no
  `/opt/homebrew` paths; `Contents/Frameworks/` has `libonnxruntime`,
  `libespeak-ng`, `libpcaudio`; `espeak-ng-data` bundled.
* `spctl -a -vv`: **rejected** (expected for an ad-hoc build) — the
  README documents the Gatekeeper bypass.
* The running app was not touched (`OPEN_APP=0`), and nothing was
  pushed or released.

Still pending (user gates, D25): pushing the `v0.3.0` tag so the
workflow runs for the first time, reviewing/publishing the draft
release, and the clean-Mac checklist.

### Release record 2026-12-30

* Tag `v0.3.0` pushed (master + tag). First run of `release.yml` failed
  to compile (`TranslationSession` init needs the macOS 26 SDK; the
  `macos-15` runner default is Xcode 16.4). Added a "Select Xcode 26"
  step (`/Applications/Xcode_26*.app`) to both workflows; the tag was
  moved to that commit (no release existed yet). One rerun failed on
  GitHub runner capacity ("job was not acquired by Runner"); the next
  run succeeded in 4m33s.
* Draft release **S2STranslator 0.3.0** reviewed and **published**
  2026-12-30 14:04 UTC: assets `S2STranslator-0.3.0.zip` and
  `S2STranslator-0.3.0.zip.sha256`; `releases/latest` →
  `releases/tag/v0.3.0`.
* `ci.yml` (push/PR) failed on the fresh checkout in `PiperTests` — the
  ru/uk voice files under `mvp/voices` are gitignored local assets, so
  the two Piper tests now use `.enabled(if: voicesDir exists)` and skip
  there; `swift test` locally 75 passed.

Still open in this plan: the clean-Mac checklist (needs a clean macOS
machine + the published release).

## Acceptance criteria

1. Pushing an agreed `v*` tag produces a GitHub Release with
   `S2STranslator-<ver>.zip` and `.sha256`, built on CI without the
   local signing keychain, ad-hoc signed; the app launches on a clean
   Mac after the documented Gatekeeper step.
2. README/README.uk show the download link on the first screen and the
   exact Gatekeeper instructions (`right-click → Open` and
   `xattr -dr com.apple.quarantine …`) and the checksum check.
3. The clean-Mac checklist is filled in with the observed dialogs and
   results.
4. `CHANGELOG.md` exists; version bump instructions are recorded.
5. Notarization is clearly marked as deferred (D19) with the future
   Developer ID steps written down but not implemented.
6. The README states that after an update the permissions (and, if
   asked, the Gemini key) must be granted again (D25); `ci.yml` is green
   on the release commit.

## Git

Not pushed, no tags/releases without the user's explicit confirmation
(`AGENTS.md`). After approval, the sequence is: tag → workflow → user
publishes the release.

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_02 README voice modes](P04_02_readme_voice_modes.md)
* [P04_04 Fast first run](P04_04_fast_first_run.md)
