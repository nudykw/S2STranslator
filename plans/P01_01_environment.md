# P01_01: Environment

## Goal

Reproducible MVP environment: venv, installed dependencies, `--check`
and `pytest` green. Without this the other Phase 1 tasks are
unverifiable.

## Inputs

* [`mvp/pyproject.toml`](../mvp/pyproject.toml),
  [`mvp/config.example.yaml`](../mvp/config.example.yaml).
* [`status_current.md`](status_current.md) — snapshot: `pytest` failed
  without a manual `numpy` install.

## Implementation steps

1. Fix `pyproject.toml`: add `numpy` to the `dev` extra (mixer tests
   import numpy). Remove `requirements.txt` — the single source of truth
   for dependencies is the extras in `pyproject.toml`. ✅
2. Create `mvp/.venv` on **Python 3.14** (`python3.14 -m venv .venv`).
   3.15 does not fit: `onnxruntime`/`piper-phonemize` have no cp315
   wheels, `.[tts]` does not install (verified by dry-run 2026-12-26;
   decision D9). ✅
3. Install everything at once:
   `.venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'` (including
   `torch` via `argostranslate`; `piper` lands in PATH from the
   `piper-tts` package). ✅
4. Record the result: `.venv/bin/pip freeze | grep -v '^s2st-mvp'` →
   `mvp/requirements.lock`. ✅
5. Add `tests/test_cli.py`: subprocess run — valid
   `config.example.yaml` → exit 0; invalid config → exit 1. The
   `--check` semantics are fixed: exit 0 ⇔ config is valid, environment
   is report-only (no `__main__.py` change; `--strict` is P01_08). ✅
6. Run from `mvp/.venv`: `--check` (config OK, environment report
   without crashes), `--list-devices` (graceful degradation without
   BlackHole), `pytest -q`. ✅
7. Update `status_current.md`. BlackHole does not block the task:
   installation is the user's action, a separate line in the status. ✅

## Files created

| File | Description | Status |
|---|---|---|
| `mvp/.venv/` | Virtual environment (Python 3.14) | ✅ |
| [`mvp/requirements.lock`](../mvp/requirements.lock) | Freeze of the installed environment | ✅ |
| [`mvp/tests/test_cli.py`](../mvp/tests/test_cli.py) | CLI exit-code tests | ✅ |

## Files changed

| File | Change | Status |
|---|---|---|
| [`mvp/pyproject.toml`](../mvp/pyproject.toml) | `numpy` in the `dev` extra | ✅ |
| `mvp/requirements.txt` | Removed (source of truth — extras) | ✅ |
| [`AGENTS.md`](../AGENTS.md), [`mvp/README.md`](../mvp/README.md) | Canonical install command | ✅ |

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| `pytest -q` | unit | 12 passed (10 + 2 in `test_cli.py`) | ✅ |
| `--check` | smoke | config OK; environment reports without crashing | ✅ |
| `--list-devices` | smoke | Clear error without BlackHole | ✅ |

## Acceptance criteria

1. `python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'`
   from a clean venv — green.
2. `--check`: config OK, environment report printed without crashes;
   exit 0 with a valid config.
3. `pytest -q` green.
4. `requirements.lock` recorded; `requirements.txt` removed.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P01_01: MVP environment on Python 3.14, fix dev extra |

---

## Links

* [Phase 1 Overview](P01_phase_python_mvp.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
