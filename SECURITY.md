# Security policy

S2STranslator is a local-first macOS app; still, please report security
issues responsibly rather than in a public issue.

## Reporting a vulnerability

Use GitHub's private vulnerability reporting: open the repository's
**Security** tab → **Report a vulnerability** (Security Advisories).
Please include:

- the app version (menu-bar → Settings → About, or the release tag),
- macOS version and Apple Silicon model,
- steps to reproduce, and what data or permission is at risk.

We will acknowledge the report and agree on a disclosure timeline with you
before any public write-up.

## Scope notes

- The Gemini API key is stored only in the macOS Keychain (never in
  `config.yaml`); `engine.mode: direct` is opt-in and sends captured audio
  to Google's cloud — that is documented behaviour, not a vulnerability.
- Release builds are currently ad-hoc signed (no Apple Developer ID yet);
  Gatekeeper bypass steps are documented in the README. A tampered
  download is covered by the release `.sha256` file — verify it.
- Please do not attach API keys, tokens or private audio recordings to
  issues or PRs.
