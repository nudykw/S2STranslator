"""Direct speech-to-speech (P03_07): protocol, language mapping, config.

The real SeamlessM4T engine needs the heavy fairseq2 stack and an
~8.5 GiB checkpoint, so it is exercised only by the live spike
(see plans/P03_07_direct_s2s.md Stage 1). Here the protocol is
tested through a fake engine.
"""

import numpy as np
import pytest

from s2st import s2s
from s2st.config import ConfigError, load_config


class FakeS2S:
    """Echoes the input back, records the target language."""

    def __init__(self):
        self.seen_targets = []

    def translate(self, samples, target):
        self.seen_targets.append(target)
        return np.asarray(samples, dtype=np.float32).copy()


def test_fake_engine_satisfies_protocol_shape():
    engine = FakeS2S()
    samples = np.zeros(16000, dtype=np.float32)
    out = engine.translate(samples, "uk")
    assert out.shape == (16000,)
    assert engine.seen_targets == ["uk"]


def test_to_639_3_known_codes():
    assert s2s.to_639_3("uk") == "ukr"
    assert s2s.to_639_3("ru") == "rus"
    assert s2s.to_639_3("en") == "eng"
    assert s2s.to_639_3("UK") == "ukr"  # case-insensitive


def test_to_639_3_unknown_passes_through():
    assert s2s.to_639_3("tlh") == "tlh"


def test_validate_rejects_2d():
    with pytest.raises(ValueError, match="1-D mono"):
        s2s._validate(np.zeros((2, 16000), dtype=np.float32))


def test_validate_coerces_dtype():
    out = s2s._validate(np.zeros(10, dtype=np.float64))
    assert out.dtype == np.float32


def test_config_defaults_to_cascade(tmp_path):
    cfg = tmp_path / "config.yaml"
    cfg.write_text("engine:\n  stt: mlx-whisper\n")
    loaded = load_config(cfg)
    assert loaded.engine.mode == "cascade"
    assert loaded.engine.s2s_backend == "seamless-m4t"


def test_config_direct_mode(tmp_path):
    cfg = tmp_path / "config.yaml"
    cfg.write_text("engine:\n  mode: direct\n  s2s_backend: seamless-m4t\n")
    assert load_config(cfg).engine.mode == "direct"


def test_config_rejects_bad_mode(tmp_path):
    cfg = tmp_path / "config.yaml"
    cfg.write_text("engine:\n  mode: banana\n")
    with pytest.raises(ConfigError, match="engine.mode"):
        load_config(cfg)


def test_config_rejects_bad_s2s_backend(tmp_path):
    cfg = tmp_path / "config.yaml"
    cfg.write_text("engine:\n  s2s_backend: qwen-omni\n")
    with pytest.raises(ConfigError, match="engine.s2s_backend"):
        load_config(cfg)
