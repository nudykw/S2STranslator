"""Config loading/validation tests (no audio hardware needed)."""

from pathlib import Path

import pytest
import yaml

from s2st.config import ConfigError, load_config

EXAMPLE = Path(__file__).resolve().parents[1] / "config.example.yaml"


def _write(tmp_path: Path, data: dict) -> Path:
    path = tmp_path / "config.yaml"
    path.write_text(yaml.safe_dump(data), encoding="utf-8")
    return path


def test_example_config_is_valid():
    cfg = load_config(EXAMPLE)
    assert cfg.target.language == "ru"
    assert cfg.target.voice.startswith("ru_RU-")
    assert cfg.audio.mixer.source == 0.0  # original muted by default
    assert cfg.source.language == "auto"


def test_missing_file_is_config_error(tmp_path):
    with pytest.raises(ConfigError):
        load_config(tmp_path / "does-not-exist.yaml")


def test_target_language_restricted_to_ru_uk(tmp_path):
    with pytest.raises(ConfigError):
        load_config(_write(tmp_path, {"target": {"language": "de", "voice": "de_DE-x"}}))


def test_voice_must_match_target_language(tmp_path):
    with pytest.raises(ConfigError):
        load_config(_write(tmp_path, {"target": {"language": "uk", "voice": "ru_RU-denis-medium"}}))


def test_gain_out_of_range_rejected(tmp_path):
    with pytest.raises(ConfigError):
        load_config(_write(tmp_path, {"audio": {"mixer": {"master": 1.5}}}))
