# Repository metadata — applied 2026-12-30 (approved by the owner, D27)

**Applied:** description, homepage (`#readme`), topics — the 12 listed
below — via `gh repo edit`, and Discussions (`hasDiscussionsEnabled:
true`) via the GraphQL `updateRepository` mutation. Verified with
`gh repo view --json description,homepageUrl,repositoryTopics,hasDiscussionsEnabled`.

**Still manual:** Settings → General → Social preview → upload
`docs/social-preview.png` (GitHub has no API for the social preview).

Original commands kept for reference:

```bash
gh repo edit nudykw/S2STranslator \
  --description "Real-time speech-to-speech translation for any macOS app — local-first, no virtual audio driver, menu-bar app" \
  --add-topic macos --add-topic swiftui --add-topic speech-to-speech \
  --add-topic translation --add-topic on-device --add-topic local-first \
  --add-topic menubar-app --add-topic apple-silicon --add-topic whisper \
  --add-topic piper --add-topic tinyasr --add-topic core-audio \
  --homepage "https://github.com/nudykw/S2STranslator#readme"
```

Notes:

- **Website** in 2026 points either to a release asset or the README
  anchor (`#readme` is what GitHub displays; a one-screen page is
  optional/out of scope).
- **Discussions**: enable via the repository Settings → Features →
  Discussions (or `gh repo edit` does not cover Discussions; do it in the
  UI), then check that `.github/ISSUE_TEMPLATE/config.yml` link resolves.
- **Social preview**: upload `docs/social-preview.png` in Settings →
  General → Social preview.
- Issue templates, `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md` are
  already in the repository (files only — no GitHub API calls made).
