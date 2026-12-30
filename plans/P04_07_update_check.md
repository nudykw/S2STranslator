# P04_07: Lightweight update check (GitHub Releases, no Sparkle)

> **Status: ✅ done 2026-12-30 (D29).** Checks the latest GitHub release on
> launch (silent) and by button in Settings → About; nothing to sign,
> host or maintain beyond the existing releases.

## Goal

Tell the user when a newer release exists without adding Sparkle: the app
is ad-hoc signed (D19), so every update still needs the user to re-grant
Screen & System Audio permission (and maybe the Gemini key — D25). Under
that constraint a lightweight "new version available → open the release
page" is the right amount of auto-update. Sparkle is deferred until a
Developer ID exists or the app has real users (D29).

## Inputs

* `plans/0000_main.md` — D19 (no Developer ID/notarization now), D25
  (ad-hoc consequences documented), D29 (this decision).
* `plans/P04_03_distribution_without_notarization.md` — release assets
  (`dmg`/`zip` + `.sha256`), `releases/latest` URL.
* GitHub REST API: `GET /repos/nudykw/S2STranslator/releases/latest`
  (`tag_name`, `html_url`, `draft`, `prerelease`).
* `native/App/Sources/SettingsView.swift` (About tab),
  `native/App/Sources/MenuBarView.swift`, `native/App/Sources/AppState.swift`.

## Design

* `S2STCore/UpdateChecker.swift`: pure logic — `normalizedVersion`,
  `isNewer(candidate, than:)` (numeric dotted compare), `latestRelease
  (from:)` (draft/prerelease ignored), `availableUpdate(from:currentVersion:)`;
  constants for the API URL and the release page fallback.
* `AppState`: `checkForUpdates()` (URLSession, 15 s timeout, 2xx check,
  errors only surface as `updateCheckFailed`), `appVersion` from
  `CFBundleShortVersionString`, `availableUpdate`, `checkingForUpdates`,
  `updateCheckFinished`, `updateCheckFailed`, `openReleasePage()`; one
  silent best-effort check per launch in `init()`.
* UI: Settings → About → "Updates" section: `Version <appVersion>`,
  "Check for updates" (spinner while running), then either "You have the
  latest version", "Could not check for updates" or "Update available:
  <version>" + "Open release page". Menu-bar popover: a small "Update
  available: <version>" button when known.
* Failure policy: a failed/offline check is silent at launch and only a
  secondary caption after a manual attempt; never blocks anything.

## Implementation steps

- [x] `UpdateChecker` in `S2STCore` + 4 tests (`UpdateCheckerTests`).
- [x] `AppState.checkForUpdates()` / `appVersion` / `openReleasePage()` +
      silent launch check.
- [x] Settings → About "Updates" section + popover "Update available" row.
- [x] 7 new localization keys × 9 locales (Updates, Version, Check for
      updates, Update available:, Open release page, You have the latest
      version, Could not check for updates).
- [x] README.md / README.uk.md mention the update check.
- [x] `swift test` 79 passed; live check on the installed app: Settings
      shows "Версія 0.3.0" and after the manual check "У вас остання
      версія" (v0.3.0 is the latest release).

## Created / changed files

* New: `native/Sources/S2STCore/UpdateChecker.swift`,
  `native/Tests/S2STCoreTests/UpdateCheckerTests.swift`,
  `plans/P04_07_update_check.md`.
* Changed: `native/App/Sources/AppState.swift`,
  `native/App/Sources/SettingsView.swift`,
  `native/App/Sources/MenuBarView.swift`,
  `native/App/Resources/Localizable.xcstrings`, `README.md`,
  `README.uk.md`, `plans/0000_main.md` (D29),
  `plans/P04_phase_productization.md`, `plans/status_current.md`.

## Tests

* `swift test`: version comparison (numeric dotted, `v` prefix, equal is
  not newer, 0.10 > 0.9), JSON parsing, draft/prerelease/malformed
  payloads ignored, `availableUpdate` only for newer versions.
* Live: installed app — Settings → About shows the version and the
  manual check returns "you have the latest version" for 0.3.0.
* Not covered live: the "update available" banner (would need a newer
  published release); covered by the unit tests.

## Acceptance criteria

1. Settings → About shows the app version and a "Check for updates"
   button; a newer release shows "Update available: <version>" with an
   "Open release page" button; up-to-date and failure states are shown.
2. A silent check runs once per launch without blocking or alerting.
3. No Sparkle, no signing keys, no appcast: only the public GitHub API.
4. All new strings exist in the 9 locales; `swift test` green (79).

## Git

Not pushed without the user's explicit confirmation (hard rule in
`AGENTS.md`).

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Phase 4 overview](P04_phase_productization.md)
* [P04_03 Distribution](P04_03_distribution_without_notarization.md)
