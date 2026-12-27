"""Text-to-speech: Piper only in the MVP (voices for ru and uk confirmed).

Kokoro is excluded — no ru/uk voices (docs/engines.md). Voice catalog
below was verified against huggingface.co/rhasspy/piper-voices on
2026-12-26: ru voices exist only as `medium`; uk mykyta/oleksa/tetiana
exist only as `high`. Download with `scripts/download_voices.py`.
"""

from __future__ import annotations

from pathlib import Path
from typing import Protocol

import numpy as np

SAMPLE_RATE = 16_000  # pipeline rate; Piper voices natively run at 22050 Hz

PIPER_VOICES: dict[str, tuple[str, ...]] = {
    "ru": (
        "ru_RU-denis-medium",
        "ru_RU-dmitri-medium",
        "ru_RU-irina-medium",
        "ru_RU-natasha-medium",
        "ru_RU-ruslan-medium",
    ),
    "uk": (
        "uk_UA-lada-medium",
        "uk_UA-lada-x_low",
        "uk_UA-mykyta-high",
        "uk_UA-oleksa-high",
        "uk_UA-tetiana-high",
        "uk_UA-ukrainian_tts-medium",
    ),
}


class TTSEngine(Protocol):
    def synthesize(self, text: str, voice: str) -> np.ndarray:
        """Synthesize ``text`` with ``voice``; returns mono float32 samples."""
        ...


def _resample_linear(samples: np.ndarray, src_rate: int, dst_rate: int) -> np.ndarray:
    """Linear-interpolation resampling; identity when rates already match."""
    if src_rate == dst_rate:
        return samples
    if samples.size == 0:
        return np.zeros(0, dtype=np.float32)
    target_len = round(len(samples) * dst_rate / src_rate)
    src_pos = np.linspace(0, len(samples) - 1, target_len)
    return np.interp(src_pos, np.arange(len(samples)), samples).astype(np.float32)


class PiperTTS:
    """piper-tts (``PiperVoice``), voice file from ``voices/<voice>.onnx``.

    Synthesize synchronously and resample to 16 kHz mono float32 (the
    pipeline rate). Playback queue lives in the pipeline (P01_07), not
    here. Voice instances are cached per voice id.
    """

    def __init__(self, voices_dir: str | Path | None = None) -> None:
        self.voices_dir = Path(voices_dir) if voices_dir else (
            Path(__file__).resolve().parents[2] / "voices"
        )
        self._voices: dict[str, object] = {}

    def _load(self, voice: str) -> object:
        if voice not in self._voices:
            path = self.voices_dir / f"{voice}.onnx"
            if not path.is_file():
                raise RuntimeError(
                    f"voice file not found: {path} — download it with "
                    f".venv/bin/python scripts/download_voices.py {voice}"
                )
            try:
                from piper_tts import PiperVoice
            except ImportError:
                try:
                    from piper import PiperVoice  # older piper-tts releases
                except ImportError as exc:
                    raise RuntimeError(
                        "piper-tts not installed (pip install -e '.[tts]')"
                    ) from exc
            self._voices[voice] = PiperVoice.load(path)
        return self._voices[voice]

    def _synthesize_once(self, text: str, voice: str, length_scale: float) -> np.ndarray:
        from piper_tts.config import SynthesisConfig

        chunks: list[np.ndarray] = []
        sample_rate: int | None = None
        for chunk in self._load(voice).synthesize(  # type: ignore[attr-defined]
            text, syn_config=SynthesisConfig(length_scale=length_scale)
        ):
            if sample_rate is None:
                sample_rate = int(chunk.sample_rate)
            chunks.append(np.asarray(chunk.audio_float_array, dtype=np.float32))
        if not chunks:
            return np.zeros(0, dtype=np.float32)
        return _resample_linear(
            np.concatenate(chunks), sample_rate or SAMPLE_RATE, SAMPLE_RATE
        )

    def synthesize(
        self,
        text: str,
        voice: str,
        *,
        target_duration: float | None = None,
        length_scale: float = 1.0,
    ) -> np.ndarray:
        """Synthesize ``text``; with ``target_duration`` (seconds) pick
        ``length_scale`` so the audio matches it (clamped to [0.7, 1.4]).
        Without it, use ``length_scale`` as given."""
        if not text.strip():
            return np.zeros(0, dtype=np.float32)
        audio = self._synthesize_once(text, voice, length_scale)
        if target_duration is None or audio.size == 0:
            return audio
        duration = len(audio) / SAMPLE_RATE
        if abs(duration - target_duration) / target_duration <= 0.10:
            return audio
        # Piper duration scales ~linearly with length_scale: >1 slows
        # down, <1 speeds up. TTS is ~10x realtime, so a second pass
        # is cheap.
        adjusted = min(1.4, max(0.7, length_scale * target_duration / duration))
        if abs(adjusted - length_scale) < 0.02:
            return audio
        return self._synthesize_once(text, voice, adjusted)
