"""VAD: validation, silence handling, missing model, real-audio segments."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from s2st.vad import SAMPLE_RATE, SileroVAD

SMOKE_WAV = Path(__file__).resolve().parents[1] / "smoke_capture.wav"


def _load_wav(path: Path) -> np.ndarray:
    import wave

    with wave.open(str(path), "rb") as wf:
        assert wf.getframerate() == SAMPLE_RATE
        assert wf.getnchannels() == 1
        return (
            np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16)
            .astype(np.float32)
            / 32767.0
        )


def test_empty_and_wrong_shape_are_handled():
    vad = SileroVAD()
    assert vad.segment(np.zeros(0, dtype=np.float32), 2.0) == []
    with pytest.raises(ValueError, match="1-D"):
        vad.segment(np.zeros((10, 2), dtype=np.float32), 2.0)
    with pytest.raises(ValueError, match="chunk_seconds"):
        vad.segment(np.zeros(160, dtype=np.float32), 0.0)


def test_missing_model_is_clear_error(tmp_path: Path):
    with pytest.raises(RuntimeError, match="Silero VAD model not found"):
        SileroVAD(model_path=tmp_path / "nope.onnx").segment(
            np.zeros(320, dtype=np.float32), 2.0
        )


def test_silence_yields_no_phrases():
    assert SileroVAD().segment(np.zeros(SAMPLE_RATE, dtype=np.float32), 2.0) == []


@pytest.mark.skipif(not SMOKE_WAV.is_file(), reason="smoke_capture.wav not recorded yet")
@pytest.mark.skipif(not SMOKE_WAV.is_file(), reason="smoke_capture.wav not recorded yet")
def test_streaming_max_speech_duration_caps_phrases():
    # P01_08 latency fix: a long speech run must be finalized at
    # max_speech_duration, not wait for a pause.
    vad = SileroVAD(max_speech_duration=1.0)
    vad.reset()
    phrases = []
    audio = _load_wav(SMOKE_WAV)
    for start in range(0, len(audio), 320):
        phrases.extend(vad.feed(audio[start : start + 320]))
    phrases.extend(vad.flush())
    assert phrases
    assert all(len(p) <= 1.3 * SAMPLE_RATE for p in phrases)


def test_real_speech_segments_and_chunk_cap():
    phrases = SileroVAD().segment(_load_wav(SMOKE_WAV), 2.0)
    assert len(phrases) >= 1
    assert all(p.ndim == 1 and p.dtype == np.float32 for p in phrases)
    assert all(len(p) <= 2 * SAMPLE_RATE for p in phrases)

    capped = SileroVAD().segment(_load_wav(SMOKE_WAV), 1.0)
    assert len(capped) >= len(phrases)
    assert all(len(p) <= SAMPLE_RATE for p in capped)
