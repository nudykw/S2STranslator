"""TTS: resampling helper, missing voice, real synthesis ru/uk."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from s2st.tts import PIPER_VOICES, SAMPLE_RATE, PiperTTS, _resample_linear

VOICES_DIR = Path(__file__).resolve().parents[1] / "voices"


def test_resample_identity_and_length():
    samples = np.linspace(-1, 1, 2205, dtype=np.float32)
    assert _resample_linear(samples, 22050, 22050) is samples
    resampled = _resample_linear(samples, 22050, 16000)
    assert len(resampled) == 1600
    assert np.allclose(resampled[0], samples[0])
    assert np.allclose(resampled[-1], samples[-1])
    assert _resample_linear(np.zeros(0, dtype=np.float32), 22050, 16000).size == 0


def test_missing_voice_is_clear_error(tmp_path: Path):
    with pytest.raises(RuntimeError, match="voice file not found"):
        PiperTTS(voices_dir=tmp_path).synthesize("Привет", "ru_RU-denis-medium")


def test_empty_text_synthesizes_to_empty():
    assert PiperTTS().synthesize("   ", "ru_RU-denis-medium").size == 0


@pytest.mark.skipif(
    not (VOICES_DIR / "ru_RU-denis-medium.onnx").is_file(),
    reason="ru_RU-denis-medium not downloaded",
)
def test_synthesizes_ru_at_pipeline_rate():
    audio = PiperTTS().synthesize("Привет, как дела?", "ru_RU-denis-medium")
    assert audio.dtype == np.float32
    assert audio.ndim == 1
    assert len(audio) > SAMPLE_RATE // 2  # at least 0.5 s of speech
    assert np.max(np.abs(audio)) > 0.01


@pytest.mark.skipif(
    not (VOICES_DIR / "uk_UA-lada-medium.onnx").is_file(),
    reason="uk_UA-lada-medium not downloaded",
)
def test_synthesizes_uk_at_pipeline_rate():
    audio = PiperTTS().synthesize("Привіт, як справи?", "uk_UA-lada-medium")
    assert audio.dtype == np.float32
    assert len(audio) > SAMPLE_RATE // 2
    assert np.max(np.abs(audio)) > 0.01


@pytest.mark.skipif(
    not (VOICES_DIR / "ru_RU-denis-medium.onnx").is_file(),
    reason="ru_RU-denis-medium not downloaded",
)
def test_auto_speed_hits_target_duration():
    tts = PiperTTS()
    text = "Привет, как дела? Рад тебя слышать, давно не виделись."
    base = tts.synthesize(text, "ru_RU-denis-medium")
    base_duration = len(base) / SAMPLE_RATE
    target = base_duration / 1.3
    adjusted = tts.synthesize(
        text, "ru_RU-denis-medium", target_duration=target
    )
    assert abs(len(adjusted) / SAMPLE_RATE - target) / target <= 0.15


@pytest.mark.skipif(
    not (VOICES_DIR / "ru_RU-denis-medium.onnx").is_file(),
    reason="ru_RU-denis-medium not downloaded",
)
def test_manual_length_scale_changes_duration():
    tts = PiperTTS()
    text = "Привет, как дела? Рад тебя слышать, давно не виделись."
    fast = tts.synthesize(text, "ru_RU-denis-medium", length_scale=0.8)
    slow = tts.synthesize(text, "ru_RU-denis-medium", length_scale=1.2)
    assert len(fast) < len(slow)


def test_catalog_voices_match_config_defaults():
    assert "ru_RU-denis-medium" in PIPER_VOICES["ru"]
    assert "uk_UA-lada-medium" in PIPER_VOICES["uk"]
