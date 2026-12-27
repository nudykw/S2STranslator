# P01_05: Translation — Argos Translate

## Goal

Offline translation of a phrase into `ru`/`uk` via Argos Translate;
check language-pair availability at startup; Ollama — fallback by flag
only.

## Inputs

* `Translator` protocol in [`mvp/src/s2st/mt.py`](../mvp/src/s2st/mt.py).
* `engine.mt` (default `argos`).

## Implementation steps

1. Implement `ArgosTranslator.translate(text, src_lang, dst_lang)`; the
   pipeline resolves `auto` via the language detected by STT. ✅
2. Packages installed: `en→ru`, `en→uk`, `de→en` (Argos has no direct
   `de→ru`/`de→uk` — German goes pivot via English). ✅
3. Pair check in `--check`: the environment report shows whether the
   pair for `target.language` exists; a missing pair → `RuntimeError`
   listing installed pairs, not a half-translated sentence. ✅
4. Ollama backend — only with `engine.mt: ollama`; not required. ✅
5. Latency measurement: first call 1.57 s (model load), warm **0.12 s**
   — inside the 0.05–0.3 s target. ✅
   Trap: the sentencizer must be MiniSBD — stanza breaks on
   torch >= 2.6 (`weights_only`). Forced via `chunk_type = MINISBD`.

## Files changed

| File | Change | Status |
|---|---|---|
| [`mvp/src/s2st/mt.py`](../mvp/src/s2st/mt.py) | `ArgosTranslator` + `OllamaTranslator` implementations | ✅ |
| [`mvp/src/s2st/__main__.py`](../mvp/src/s2st/__main__.py) | Pair check in `--check` | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| en→ru, en→uk, de→ru (pivot) examples | integration | Translation is meaningful | ✅ |
| `--check` | smoke | Pair for `target.language` — OK | ✅ |

## Acceptance criteria

1. Translation works for pairs with `ru`/`uk` as the target language. ✅
2. A missing pair is detected before the first request. ✅
3. Ollama is not required for the MVP to work. ✅

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P01_05: translation on Argos Translate |

---

## Links

* [Phase 1 Overview](P01_phase_python_mvp.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Engines](../docs/engines.md)
