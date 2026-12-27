# Phase 0: Research + scaffold

## Goal

Understand what already exists, check engines on `ru`/`uk`, record
decisions, and build the MVP scaffold with interfaces — before writing
the pipeline.

## Dependencies

None — starting phase.

## Result

```
decisions overview (docs/research.md) → engine audit on ru/uk (docs/engines.md)
        → scaffold: README, AGENTS.md, docs, skills, MVP interfaces
```

## Subtasks

| Plan | Description | Status |
|---|---|---|
| [P00_01_research_existing_solutions](P00_01_research_existing_solutions.md) | Survey of existing solutions | ✅ |
| [P00_02_engine_ru_uk_audit](P00_02_engine_ru_uk_audit.md) | Check STT/MT/TTS on ru/uk | ✅ |
| [P00_03_skeleton_config_interfaces](P00_03_skeleton_config_interfaces.md) | Scaffold: config, engine protocols, mixer, `--check` | ✅ |

## Phase acceptance criteria

1. Engines for every stage are selected with confirmed `ru`/`uk` support.
2. Engine interfaces are fixed as protocols; the pipeline depends only on them.
3. Config validates: `target ∈ {ru, uk}`, voice ↔ language, gains in [0, 1].
4. `--check` works without BlackHole and without `sounddevice`.

## Testing

| Test | Type | Description |
|---|---|---|
| `test_config.py` | unit | config validation, voice ↔ language, gain ranges |
| `test_mixer.py` | unit | mixer formula, clipping, padding |
| `--check` | smoke | config OK, environment reports without crashing |

---

## Links

* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
