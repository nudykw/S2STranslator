"""Pipeline: phrase flow through injected fakes, mixer gains, factory errors."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from s2st.config import load_config
from s2st.pipeline import Pipeline
from s2st.stt import Transcript

EXAMPLE = Path(__file__).resolve().parents[1] / "config.example.yaml"


class FakeCapture:
    def __init__(self, reads_before_stop: int = 3) -> None:
        self.reads_before_stop = reads_before_stop
        self.stopper = None
        self.reads = 0

    def open(self) -> None: ...

    def read(self, frames: int) -> np.ndarray:
        self.reads += 1
        if self.reads >= self.reads_before_stop and self.stopper is not None:
            self.stopper()
        return np.zeros(frames, dtype=np.float32)

    def close(self) -> None: ...


class FakeVAD:
    """Emits one phrase on the second feed() call."""

    def __init__(self, phrase: np.ndarray) -> None:
        self.phrase = phrase
        self.feeds = 0

    def reset(self) -> None: ...

    def feed(self, samples: np.ndarray) -> list[np.ndarray]:
        self.feeds += 1
        return [self.phrase] if self.feeds == 2 else []

    def flush(self) -> list[np.ndarray]:
        return []


class FakeSTT:
    def __init__(self) -> None:
        self.calls: list[tuple[np.ndarray, str]] = []

    def transcribe(self, samples: np.ndarray, language: str) -> Transcript:
        self.calls.append((samples, language))
        return Transcript(text="hello", detected_language="en")


class FakeMT:
    def translate(self, text: str, src_lang: str, dst_lang: str) -> str:
        assert (src_lang, dst_lang) == ("en", "ru")
        return "привет"


class FakeTTS:
    def synthesize(self, text: str, voice: str, **_kwargs: object) -> np.ndarray:
        assert text == "привет"
        assert voice == "ru_RU-denis-medium"
        return np.full(1600, 0.5, dtype=np.float32)


class FakeOutput:
    def __init__(self) -> None:
        self.written: list[np.ndarray] = []
        self.opened = False

    def open(self) -> None:
        self.opened = True

    def write(self, samples: np.ndarray) -> None:
        self.written.append(np.asarray(samples, dtype=np.float32).copy())

    def close(self) -> None:
        self.opened = False


def _make_pipeline(cfg, phrase: np.ndarray):
    capture, output = FakeCapture(), FakeOutput()
    pipeline = Pipeline(
        cfg, capture=capture, vad=FakeVAD(phrase), stt=FakeSTT(),
        mt=FakeMT(), tts=FakeTTS(), output=output,
    )
    capture.stopper = pipeline.stop
    return pipeline, capture, output


def test_source_muted_by_default_only_translation_is_written():
    cfg = load_config(EXAMPLE)
    assert cfg.audio.mixer.source == 0.0
    pipeline, _, output = _make_pipeline(cfg, np.full(3200, 0.25, dtype=np.float32))
    pipeline.run()
    assert output.opened is False  # closed on shutdown
    assert len(output.written) == 1
    mixed = np.concatenate(output.written)
    assert len(mixed) == 3200  # padded to the source phrase length
    assert np.allclose(mixed[:1600], 0.4)  # master 0.8 * translation 0.5
    assert np.allclose(mixed[1600:], 0.0)  # source dropped, padding is silence


def test_source_gain_mixes_source_and_translation():
    cfg = load_config(EXAMPLE)
    cfg.audio.mixer.master, cfg.audio.mixer.source, cfg.audio.mixer.translation = 1.0, 1.0, 1.0
    pipeline, _, output = _make_pipeline(cfg, np.full(3200, 0.25, dtype=np.float32))
    pipeline.run()
    mixed = np.concatenate(output.written)
    assert len(mixed) == 3200
    assert np.allclose(mixed[:1600], 0.75)  # 0.25 + 0.5
    assert np.allclose(mixed[1600:], 0.25)


def test_unknown_engine_raises_before_touching_hardware():
    cfg = load_config(EXAMPLE)
    cfg.engine.stt = "bogus"
    with pytest.raises(ValueError, match="unknown engine.stt"):
        Pipeline(cfg).run()


def test_vad_feed_streaming_on_real_audio():
    pytest.importorskip("sherpa_onnx")
    smoke = Path(__file__).resolve().parents[1] / "smoke_capture.wav"
    if not smoke.is_file():
        pytest.skip("smoke_capture.wav not recorded yet")
    import wave

    from s2st.vad import SileroVAD

    with wave.open(str(smoke), "rb") as wf:
        audio = (
            np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16)
            .astype(np.float32)
            / 32767.0
        )
    vad = SileroVAD()
    vad.reset()
    phrases = []
    for start in range(0, len(audio), 320):
        phrases.extend(vad.feed(audio[start : start + 320]))
    phrases.extend(vad.flush())
    assert len(phrases) >= 1
