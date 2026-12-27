"""Capture stage: system audio from a virtual device (BlackHole in MVP).

Protocol only — the concrete backend is selected by ``audio.capture_device``
in the config. Contract: mono float32, 16 kHz (the rate Whisper expects).
Conversion to 16 kHz mono happens here, not in the pipeline.
"""

from __future__ import annotations

from typing import Any, Protocol

import numpy as np

SAMPLE_RATE = 16_000  # Hz, mono — what Whisper expects


class CaptureBackend(Protocol):
    def open(self) -> None: ...

    def read(self, frames: int) -> np.ndarray:
        """Read ``frames`` samples; mono float32 @ 16 kHz."""
        ...

    def close(self) -> None: ...


def resolve_device_index(
    devices: list[dict[str, Any]], device_name: str, *, output: bool = False
) -> int:
    """Index of the first input (or output) device matching ``device_name``.

    Case-insensitive substring match. Raises :class:`RuntimeError` with a
    clear message (not a raw CoreAudio error) when nothing matches.
    """
    key = "max_output_channels" if output else "max_input_channels"
    kind = "output" if output else "input"
    needle = device_name.lower()
    candidates = [d for d in devices if int(d.get(key, 0)) > 0]
    for idx, device in enumerate(devices):
        if int(device.get(key, 0)) == 0:
            continue
        if needle in str(device.get("name", "")).lower():
            return idx
    available = ", ".join(str(d.get("name", "?")) for d in candidates) or "none"
    raise RuntimeError(
        f"{kind} device {device_name!r} not found — check "
        f"audio.{'output_device' if output else 'capture_device'}. "
        f"Available {kind}s: {available}"
    )


class BlackHoleCapture:
    """sounddevice InputStream on ``device_name`` (16 kHz mono float32).

    ``sounddevice`` is imported lazily in :meth:`open` so this module stays
    importable without it (``--check`` must work without it installed).
    """

    def __init__(self, device_name: str) -> None:
        self.device_name = device_name
        self._stream: Any = None
        self._last_rms = 0.0
        self._last_peak = 0.0

    def open(self) -> None:
        try:
            import sounddevice as sd
        except ImportError as exc:
            raise RuntimeError(
                "sounddevice not installed (pip install -e '.[audio]')"
            ) from exc
        index = resolve_device_index(sd.query_devices(), self.device_name)
        self._stream = sd.InputStream(
            device=index,
            samplerate=SAMPLE_RATE,
            channels=1,
            dtype="float32",
        )
        self._stream.start()

    def read(self, frames: int) -> np.ndarray:
        if self._stream is None:
            raise RuntimeError("capture not open — call open() first")
        if frames <= 0:
            raise ValueError(f"frames must be positive, got {frames}")
        data, _status = self._stream.read(frames)
        samples = np.asarray(data, dtype=np.float32).reshape(-1)
        self._last_rms = float(np.sqrt(np.mean(samples.astype(np.float64) ** 2)))
        self._last_peak = float(np.max(np.abs(samples))) if samples.size else 0.0
        return samples

    def last_level(self) -> tuple[float, float]:
        """(RMS, peak) of the most recent :meth:`read` frame; (0, 0) before any."""
        return self._last_rms, self._last_peak

    def close(self) -> None:
        if self._stream is not None:
            try:
                self._stream.stop()
            finally:
                self._stream.close()
                self._stream = None
