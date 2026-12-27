"""VAD / utterance segmentation: split a mono stream into speech phrases.

Without VAD, Whisper hallucinates on music and silence. Phrase window comes
from ``engine.chunk_seconds`` in the config. Contract: input mono float32
@ 16 kHz, output = list of utterance arrays (one phrase each).

Backend: sherpa-onnx + Silero VAD (decision in ``plans/0000_main.md``).
The ONNX model is downloaded once to ``mvp/models/silero_vad.onnx``
(gitignored); see :meth:`SileroVAD._load` for the source URL.
"""

from __future__ import annotations

from pathlib import Path
from typing import Protocol

import numpy as np

SAMPLE_RATE = 16_000
_FEED_CHUNK = 320  # 20 ms — sherpa-onnx buffers internally
_DEFAULT_MODEL = (
    Path(__file__).resolve().parents[2] / "models" / "silero_vad.onnx"
)
_MODEL_URL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/"
    "asr-models/silero_vad.onnx"
)


class VAD(Protocol):
    """Voice-activity segmentation interface."""

    def segment(self, samples: np.ndarray, chunk_seconds: float) -> list[np.ndarray]:
        """Return speech phrases; drop pure-silence / too-short chunks."""
        ...


class SileroVAD:
    """Silero VAD via sherpa-onnx.

    Threshold ~0.5, min phrase ~0.3 s (sherpa-onnx defaults in the config
    below). ``max_speech_duration`` bounds the streaming phrase window:
    sherpa-onnx finalizes the current segment once it exceeds it, so a
    long speech run does not wait for a pause (the P01_08 latency fix).
    ``chunk_seconds`` in :meth:`segment` caps batch phrases the same way.
    """

    def __init__(
        self,
        model_path: str | Path = _DEFAULT_MODEL,
        threshold: float = 0.5,
        min_silence_duration: float = 0.25,
        min_speech_duration: float = 0.3,
        max_speech_duration: float = 20.0,
    ) -> None:
        self.model_path = Path(model_path)
        self.threshold = threshold
        self.min_silence_duration = min_silence_duration
        self.min_speech_duration = min_speech_duration
        self.max_speech_duration = max_speech_duration
        self._detector: object | None = None

    def _load(self) -> object:
        if self._detector is not None:
            return self._detector
        if not self.model_path.is_file():
            raise RuntimeError(
                f"Silero VAD model not found: {self.model_path} — download it "
                f"once with: curl -L {_MODEL_URL} -o {self.model_path}"
            )
        try:
            import sherpa_onnx
        except ImportError as exc:
            raise RuntimeError(
                "sherpa-onnx not installed (pip install -e '.[vad]')"
            ) from exc
        config = sherpa_onnx.VadModelConfig()
        config.silero_vad.model = str(self.model_path)
        config.silero_vad.threshold = self.threshold
        config.silero_vad.min_silence_duration = self.min_silence_duration
        config.silero_vad.min_speech_duration = self.min_speech_duration
        config.silero_vad.max_speech_duration = self.max_speech_duration
        config.sample_rate = SAMPLE_RATE
        self._detector = sherpa_onnx.VoiceActivityDetector(
            config, buffer_size_in_seconds=30
        )
        return self._detector

    def reset(self) -> None:
        """Reset the streaming detector (call before a new stream)."""
        self._load().reset()  # type: ignore[attr-defined]

    def feed(self, samples: np.ndarray) -> list[np.ndarray]:
        """Feed streaming audio; return phrases completed on this call."""
        audio = np.asarray(samples, dtype=np.float32).reshape(-1)
        detector = self._load()
        for start in range(0, len(audio), _FEED_CHUNK):
            detector.accept_waveform(audio[start : start + _FEED_CHUNK])  # type: ignore[attr-defined]
        # sherpa-onnx's max_speech_duration is not a hard cap: a long
        # speech run would wait for a pause. Force-finalize the current
        # segment once it exceeds the phrase window, bounding latency.
        cap = int(round(self.max_speech_duration * SAMPLE_RATE))
        while True:
            current = detector.current_segment  # type: ignore[attr-defined]
            if current is None or len(current.samples) < cap:
                break
            detector.flush()  # type: ignore[attr-defined]
        return self._drain()

    def flush(self) -> list[np.ndarray]:
        """Flush the detector and return any remaining phrase."""
        detector = self._load()
        detector.flush()  # type: ignore[attr-defined]
        return self._drain()

    def _drain(self) -> list[np.ndarray]:
        detector = self._load()
        phrases: list[np.ndarray] = []
        while not detector.empty():  # type: ignore[attr-defined]
            # Copy first: `front` is a reference to the internal queue
            # element, and pop() invalidates its `samples`.
            speech = np.asarray(
                detector.front.samples, dtype=np.float32  # type: ignore[attr-defined]
            ).reshape(-1).copy()
            detector.pop()  # type: ignore[attr-defined]
            # Forced flushes can emit sub-minimum fragments; drop them.
            if len(speech) >= int(round(self.min_speech_duration * SAMPLE_RATE)):
                phrases.append(speech)
        return phrases

    def segment(self, samples: np.ndarray, chunk_seconds: float) -> list[np.ndarray]:
        if samples.ndim != 1:
            raise ValueError("segment expects a 1-D mono array")
        if chunk_seconds <= 0:
            raise ValueError(f"chunk_seconds must be positive, got {chunk_seconds}")
        audio = np.asarray(samples, dtype=np.float32).reshape(-1)
        if audio.size == 0:
            return []
        self.reset()
        phrases = self.feed(audio) + self.flush()
        max_samples = int(round(chunk_seconds * SAMPLE_RATE))
        capped: list[np.ndarray] = []
        for speech in phrases:
            for start in range(0, len(speech), max_samples):
                capped.append(speech[start : start + max_samples].copy())
        return capped
