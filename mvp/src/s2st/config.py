"""Config loading and validation — the single source of truth.

Targets are ONLY ``ru`` and ``uk`` (docs/engines.md, decision D1).
Voice id prefix must match ``target.language`` (``ru_RU-*`` / ``uk_UA-*``).
All mixer gains must be in [0, 1]. Raises :class:`ConfigError` on any
violation so callers (CLI, tests) get a clear message instead of a
misbehaving pipeline.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import yaml

TARGET_LANGUAGES = ("ru", "uk")
# voice id prefix per target language (Piper convention)
_VOICE_PREFIX = {"ru": "ru_RU-", "uk": "uk_UA-"}


class ConfigError(ValueError):
    """Raised when the config file is missing, malformed, or inconsistent."""


@dataclass
class SourceConfig:
    app: str | None = None  # None = whole system audio (MVP / BlackHole)
    language: str = "auto"  # "auto" or a Whisper code: en, de, ru, uk, ...


@dataclass
class TargetConfig:
    language: str = "ru"  # ONLY "ru" or "uk"
    voice: str = "ru_RU-denis-medium"


@dataclass
class MixerConfig:
    master: float = 0.8  # applied last, after channel sum
    source: float = 0.0  # 0.0 = original muted (default, see AGENTS.md §3)
    translation: float = 1.0


@dataclass
class AudioConfig:
    capture_device: str = "BlackHole 2ch"  # substring match, case-insensitive
    output_device: str = "default"
    mixer: MixerConfig = field(default_factory=MixerConfig)


@dataclass
class EngineConfig:
    stt: str = "mlx-whisper"  # mlx-whisper | faster-whisper
    stt_model: str = "large-v3-turbo"
    mt: str = "argos"  # argos | nllb | ollama (ollama = fallback only)
    tts: str = "piper"
    tts_auto_speed: bool = True  # adapt Piper length_scale to phrase length
    tts_length_scale: float = 1.0  # manual speed when tts_auto_speed is off
    chunk_seconds: float = 2.0
    latency_profile: str = "balanced"  # balanced | low-latency | quality
    mode: str = "cascade"  # cascade | direct (direct = S2ST, P03_07)
    s2s_backend: str = "seamless-m4t"  # seamless-m4t (direct mode only)


@dataclass
class AppConfig:
    source: SourceConfig = field(default_factory=SourceConfig)
    target: TargetConfig = field(default_factory=TargetConfig)
    audio: AudioConfig = field(default_factory=AudioConfig)
    engine: EngineConfig = field(default_factory=EngineConfig)


def _gain(name: str, value: Any) -> float:
    if not isinstance(value, (int, float)) or isinstance(value, bool):
        raise ConfigError(f"{name}: expected a number in [0, 1], got {value!r}")
    if not 0.0 <= float(value) <= 1.0:
        raise ConfigError(f"{name}: {value} is outside [0, 1]")
    return float(value)


def _section(raw: dict[str, Any], key: str) -> dict[str, Any]:
    value = raw.get(key, {})
    if not isinstance(value, dict):
        raise ConfigError(f"{key}: expected a mapping, got {type(value).__name__}")
    return value


def load_config(path: str | Path) -> AppConfig:
    """Load and validate a YAML config; missing keys fall back to defaults."""
    path = Path(path)
    if not path.is_file():
        raise ConfigError(f"config file not found: {path}")
    try:
        raw = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    except yaml.YAMLError as exc:
        raise ConfigError(f"{path}: invalid YAML: {exc}") from exc
    if not isinstance(raw, dict):
        raise ConfigError(f"{path}: top level must be a mapping")

    src = _section(raw, "source")
    tgt = _section(raw, "target")
    aud = _section(raw, "audio")
    eng = _section(raw, "engine")
    mix = _section(aud, "mixer")

    language = tgt.get("language", "ru")
    if language not in TARGET_LANGUAGES:
        raise ConfigError(
            f"target.language: {language!r} — allowed values are only {TARGET_LANGUAGES}"
        )

    voice = tgt.get("voice", "ru_RU-denis-medium")
    prefix = _VOICE_PREFIX[language]
    if not str(voice).startswith(prefix):
        raise ConfigError(
            f"target.voice: {voice!r} does not match target.language {language!r} "
            f"(expected prefix {prefix!r})"
        )

    chunk = eng.get("chunk_seconds", 2.0)
    if not isinstance(chunk, (int, float)) or isinstance(chunk, bool) or float(chunk) <= 0:
        raise ConfigError(f"engine.chunk_seconds: expected a positive number, got {chunk!r}")

    mode = str(eng.get("mode", "cascade"))
    if mode not in ("cascade", "direct"):
        raise ConfigError(f"engine.mode: expected cascade or direct, got {mode!r}")

    s2s_backend = str(eng.get("s2s_backend", "seamless-m4t"))
    if s2s_backend != "seamless-m4t":
        raise ConfigError(f"engine.s2s_backend: expected seamless-m4t, got {s2s_backend!r}")

    length_scale = eng.get("tts_length_scale", 1.0)
    if not isinstance(length_scale, (int, float)) or isinstance(length_scale, bool) \
            or not 0.5 <= float(length_scale) <= 2.0:
        raise ConfigError(
            f"engine.tts_length_scale: expected a number in [0.5, 2.0], got {length_scale!r}"
        )

    return AppConfig(
        source=SourceConfig(app=src.get("app"), language=str(src.get("language", "auto"))),
        target=TargetConfig(language=str(language), voice=str(voice)),
        audio=AudioConfig(
            capture_device=str(aud.get("capture_device", "BlackHole 2ch")),
            output_device=str(aud.get("output_device", "default")),
            mixer=MixerConfig(
                master=_gain("audio.mixer.master", mix.get("master", 0.8)),
                source=_gain("audio.mixer.source", mix.get("source", 0.0)),
                translation=_gain("audio.mixer.translation", mix.get("translation", 1.0)),
            ),
        ),
        engine=EngineConfig(
            stt=str(eng.get("stt", "mlx-whisper")),
            stt_model=str(eng.get("stt_model", "large-v3-turbo")),
            mt=str(eng.get("mt", "argos")),
            tts=str(eng.get("tts", "piper")),
            tts_auto_speed=bool(eng.get("tts_auto_speed", True)),
            tts_length_scale=float(length_scale),
            chunk_seconds=float(chunk),
            latency_profile=str(eng.get("latency_profile", "balanced")),
            mode=mode,
            s2s_backend=s2s_backend,
        ),
    )
