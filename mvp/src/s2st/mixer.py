"""Mixer math — pure functions, no I/O.

Formula (docs/audio.md)::

    out = master * (source_gain * source_frame + translation_gain * translation_frame)

``source_gain`` defaults to 0.0 in the config: the original is discarded
and only the translation is heard. ``master`` is applied last.
"""

from __future__ import annotations

import numpy as np


def _check_gain(name: str, value: float) -> None:
    if not 0.0 <= value <= 1.0:
        raise ValueError(f"{name}: {value} is outside [0, 1]")


def mix(
    source: np.ndarray,
    translation: np.ndarray,
    master: float,
    source_gain: float,
    translation_gain: float,
) -> np.ndarray:
    """Mix two mono float32 frames, padding the shorter one with zeros.

    Returns a float32 array clipped to [-1, 1]. Raises ValueError on
    non-1-D input or gains outside [0, 1].
    """
    if source.ndim != 1 or translation.ndim != 1:
        raise ValueError("mix expects 1-D mono arrays")
    _check_gain("master", master)
    _check_gain("source_gain", source_gain)
    _check_gain("translation_gain", translation_gain)

    n = max(len(source), len(translation))
    src = np.pad(source.astype(np.float32), (0, n - len(source)))
    tr = np.pad(translation.astype(np.float32), (0, n - len(translation)))
    return np.clip(master * (source_gain * src + translation_gain * tr), -1.0, 1.0)
