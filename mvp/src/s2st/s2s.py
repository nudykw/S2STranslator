"""Direct speech-to-speech translation (P03_07, Stage 1 spike).

Unlike the cascade (STT -> MT -> TTS), a direct engine maps a phrase
of audio to translated speech in one model call; no intermediate text
is produced. The pipeline depends only on :class:`SpeechToSpeech`;
the concrete engine is wired by config (``engine.mode: direct`` +
``engine.s2s_backend``), never hardcoded.

First implementation: SeamlessM4T v2 large (Meta, CC-BY-NC-4.0).
``seamless_communication``/fairseq2 is imported lazily inside the
class so importing this module never breaks the rest of the MVP when
the heavy stack is absent. fairseq2 ships prebuilt wheels for Apple
silicon, but its CLI only selects CUDA or CPU; on Apple Silicon this
wrapper selects MPS explicitly (unproven — the Stage 1 spike verdict
is recorded in ``plans/P03_07_direct_s2s.md``). Language codes are
ISO 639-3 (``ukr``, ``rus``, ``eng`` ...); the app's 639-1 codes are
mapped here.
"""

from __future__ import annotations

from typing import Protocol

import numpy as np

SAMPLE_RATE = 16_000

# ISO 639-1 -> ISO 639-3, for the languages SeamlessM4T v2 supports
# as speech output. Unknown codes pass through unchanged (the model
# will reject them with a clear error).
_LANG639_3: dict[str, str] = {
    "en": "eng",
    "ru": "rus",
    "uk": "ukr",
    "de": "deu",
    "fr": "fra",
    "es": "spa",
    "it": "ita",
    "pt": "por",
    "nl": "nld",
    "ja": "jpn",
    "ko": "kor",
    "zh": "cmn",
}


class SpeechToSpeech(Protocol):
    def translate(self, samples: np.ndarray, target: str) -> np.ndarray:
        """Translate mono float32 @ 16 kHz speech into ``target`` speech.

        ``target`` is an ISO 639-1 code (``"uk"``, ``"ru"`` ...).
        Returns mono float32 @ 16 kHz.
        """
        ...


def to_639_3(language: str) -> str:
    return _LANG639_3.get(language.lower(), language)


def _validate(samples: np.ndarray) -> np.ndarray:
    if samples.ndim != 1:
        raise ValueError("translate expects a 1-D mono array")
    return np.asarray(samples, dtype=np.float32).reshape(-1)


class SeamlessM4T:
    """SeamlessM4T v2 large via fairseq2 (``seamless_communication``).

    Downloads the checkpoint (~8.5 GiB) and vocoder (~160 MiB) on
    first use into ``~/.cache/fairseq2``. ``device``: ``"auto"``
    picks MPS when available, otherwise CPU (CUDA is never selected
    here — the MVP is Apple Silicon only).
    """

    def __init__(
        self,
        model: str = "seamlessM4T_v2_large",
        vocoder: str = "vocoder_v2",
        device: str = "auto",
    ) -> None:
        import torch
        from seamless_communication.inference.translator import Translator

        self.model_name = model
        self.vocoder_name = vocoder
        if device == "auto":
            device = "mps" if torch.backends.mps.is_available() else "cpu"
        # float32 on both MPS and CPU: fairseq2 kernels are not
        # reliably float16 on MPS (CUDA is the only float16 path).
        self._translator = Translator(
            model, vocoder, torch.device(device), dtype=torch.float32
        )

    def translate(self, samples: np.ndarray, target: str) -> np.ndarray:
        samples = _validate(samples)
        import torch

        waveform = torch.from_numpy(samples).unsqueeze(0)
        _text, speech = self._translator.predict(
            waveform, "S2ST", to_639_3(target)
        )
        if speech is None:
            raise RuntimeError(
                f"SeamlessM4T returned no speech for target {target!r}"
            )
        audio = speech.audio_wavs[0][0].detach().to("cpu", torch.float32).numpy()
        if speech.sample_rate != SAMPLE_RATE:
            raise RuntimeError(
                f"SeamlessM4T output sample rate {speech.sample_rate}, "
                f"expected {SAMPLE_RATE}"
            )
        return np.asarray(audio, dtype=np.float32).reshape(-1)
