# Contributing to S2STranslator

Thanks for considering a contribution! This is a small, opinionated macOS
project; the notes below keep changes reviewable and consistent.

## Where the rules live

- [`AGENTS.md`](AGENTS.md) — the working rules of the repository (code is
  English only; docs are English only except `README.uk.md`; plans in
  `plans/`; decisions in the "Decisions" table of `plans/0000_main.md`).
- [`plans/`](plans/) — phase/task plans with a decision log. If you change
  behaviour, update the relevant plan (`✅` on completed steps) and record
  new decisions in `plans/0000_main.md`.
- `.pi/skills/` — area-specific notes (audio, native app, MVP).

## Build and test

Requires macOS 15+, Apple Silicon, Xcode (full, Command Line Tools are
not enough).

```bash
cd native
brew install espeak-ng xcodegen
./scripts/fetch_onnxruntime.sh   # ONNX Runtime 1.32 (Piper)
./scripts/fetch_tinyasr.sh       # TinyASR static lib + models
swift test                       # S2STCore tests
./scripts/build_app.sh           # builds, signs (local identity or ad-hoc), installs
```

The Python MVP (`mvp/`) is kept for reference:

```bash
cd mvp && python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
.venv/bin/python -m pytest -q
```

## Pull requests

- Keep a PR focused on one behaviour; describe what you ran (`swift test`,
  live checks) in the description.
- **Code is English only** — identifiers, comments, log and error strings.
  The only exceptions are UI localization resources
  (`native/App/Resources/Localizable.xcstrings`) and speech test samples.
- **Localization:** every new UI string must be added for all 9 locales
  (en, uk, ru, de, fr, es, pt, zh-Hans, ja) in `Localizable.xcstrings`.
- **Engine interfaces stay clean:** the pipeline depends only on the
  protocols in `native/Sources/S2STCore/Protocols.swift` (and
  `mvp/src/s2st/*.py`); concrete engines are wired by config, not
  hardcoded.
- **Config is the single source of truth** for languages, voices and
  gains; validation lives in `Config.swift` / `config.py`.
- Do not commit signing material (`*.keychain-db`, `*.p12`, `*.pem`) or
  vendor bundles (`native/Vendor/` is gitignored).
- By contributing you agree your changes are licensed under MIT (see
  [`LICENSE`](LICENSE)); third-party components are listed in
  [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).

## Reporting

- Bugs / feature ideas: use the issue templates in
  [`.github/ISSUE_TEMPLATE/`](.github/ISSUE_TEMPLATE/).
- Platform interest (Windows/Linux): use the **Platform request** template
  — it feeds the demand gate in `plans/P04_06_platform_strategy.md`.
- Security issues: please follow [`SECURITY.md`](SECURITY.md).
