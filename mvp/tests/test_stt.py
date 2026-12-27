"""STT: model resolution, validation, real-audio transcription (both backends)."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from s2st.stt import FasterWhisperSTT, MLXWhisperSTT, SAMPLE_RATE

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


def test_mlx_repo_resolution():
    assert MLXWhisperSTT("large-v3-turbo").repo == "mlx-community/whisper-large-v3-turbo"
    assert MLXWhisperSTT("small").repo == "mlx-community/whisper-small"
    assert MLXWhisperSTT("custom/repo").repo == "custom/repo"


def test_transcribe_rejects_2d_input():
    with pytest.raises(ValueError, match="1-D"):
        MLXWhisperSTT("large-v3-turbo").transcribe(np.zeros((10, 2)), "auto")
    with pytest.raises(ValueError, match="1-D"):
        FasterWhisperSTT("large-v3-turbo").transcribe(np.zeros((10, 2)), "auto")


@pytest.mark.skipif(not SMOKE_WAV.is_file(), reason="smoke_capture.wav not recorded yet")
def test_mlx_transcribes_real_audio():
    pytest.importorskip("mlx_whisper")
    audio = _load_wav(SMOKE_WAV)[: SAMPLE_RATE * 3]
    transcript = MLXWhisperSTT("large-v3-turbo").transcribe(audio, "auto")
    assert transcript.detected_language == "ru"
    assert len(transcript.text) > 0


@pytest.mark.skipif(not SMOKE_WAV.is_file(), reason="smoke_capture.wav not recorded yet")
def test_mlx_forced_language():
    pytest.importorskip("mlx_whisper")
    audio = _load_wav(SMOKE_WAV)[: SAMPLE_RATE * 3]
    assert MLXWhisperSTT("large-v3-turbo").transcribe(audio, "ru").detected_language == "ru"


@pytest.mark.skipif(not SMOKE_WAV.is_file(), reason="smoke_capture.wav not recorded yet")
def test_faster_whisper_transcribes_real_audio():
    pytest.importorskip("faster_whisper")
    audio = _load_wav(SMOKE_WAV)[: SAMPLE_RATE * 3]
    transcript = FasterWhisperSTT("large-v3-turbo").transcribe(audio, "auto")
    assert transcript.detected_language == "ru"
    assert len(transcript.text) > 0
