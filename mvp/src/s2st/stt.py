"""Speech-to-text: Whisper family only (ru/uk + auto-detect).

Parakeet and Moonshine are English-only and must not be used here
(docs/engines.md). ``language="auto"`` means pass ``language=None`` to
Whisper and return the detected code alongside the text.

Primary backend: mlx-whisper (Apple Silicon). Fallback: faster-whisper
(CPU, int8) when MLX is unavailable. Short model names from
``engine.stt_model`` are resolved to ``mlx-community`` repos for the MLX
backend (``openai/whisper-*`` configs are transformers-style and
``mlx-whisper`` cannot load them); a full repo id passes through as-is.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Protocol

import numpy as np

SAMPLE_RATE = 16_000

_MLX_REPOS: dict[str, str] = {
    "tiny": "mlx-community/whisper-tiny",
    "base": "mlx-community/whisper-base",
    "small": "mlx-community/whisper-small",
    "medium": "mlx-community/whisper-medium",
    "large-v3": "mlx-community/whisper-large-v3",
    "large-v3-turbo": "mlx-community/whisper-large-v3-turbo",
}


@dataclass
class Transcript:
    text: str
    detected_language: str  # e.g. "en", "de", "ru", "uk"


class STTEngine(Protocol):
    def transcribe(self, samples: np.ndarray, language: str) -> Transcript:
        """``language`` is a Whisper code or ``"auto"``. Samples: mono float32 @ 16 kHz."""
        ...


def _resolve_mlx_repo(model: str) -> str:
    return _MLX_REPOS.get(model, model)


def _validate(samples: np.ndarray) -> np.ndarray:
    if samples.ndim != 1:
        raise ValueError("transcribe expects a 1-D mono array")
    return np.asarray(samples, dtype=np.float32).reshape(-1)


class MLXWhisperSTT:
    """mlx-whisper, model from ``engine.stt_model`` (see module docstring)."""

    def __init__(self, model: str) -> None:
        self.model = model
        self.repo = _resolve_mlx_repo(model)

    def transcribe(self, samples: np.ndarray, language: str) -> Transcript:
        try:
            import mlx_whisper
        except ImportError as exc:
            raise RuntimeError(
                "mlx-whisper not installed (pip install -e '.[stt]')"
            ) from exc
        audio = _validate(samples)
        result = mlx_whisper.transcribe(
            audio,
            path_or_hf_repo=self.repo,
            language=None if language == "auto" else language,
        )
        return Transcript(
            text=str(result["text"]).strip(),
            detected_language=str(result["language"]),
        )


class FasterWhisperSTT:
    """faster-whisper fallback (CPU, int8) for non-MLX environments."""

    def __init__(self, model: str) -> None:
        self.model = model
        self._model: object | None = None

    def _load(self) -> object:
        if self._model is None:
            try:
                from faster_whisper import WhisperModel
            except ImportError as exc:
                raise RuntimeError(
                    "faster-whisper not installed (pip install -e '.[stt-fallback]')"
                ) from exc
            self._model = WhisperModel(self.model, device="cpu", compute_type="int8")
        return self._model

    def transcribe(self, samples: np.ndarray, language: str) -> Transcript:
        audio = _validate(samples)
        segments, info = self._load().transcribe(  # type: ignore[attr-defined]
            audio, language=None if language == "auto" else language
        )
        return Transcript(
            text="".join(segment.text for segment in segments).strip(),
            detected_language=str(info.language),
        )
