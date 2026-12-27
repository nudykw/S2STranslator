"""Pipeline assembly: capture -> VAD -> STT -> MT -> TTS -> mixer -> output.

Depends only on the stage protocols, never on concrete engines. Concrete
backends are chosen from ``engine.*`` / ``audio.*`` in the config.

Three threads keep capture real-time:

* capture thread: ``read()`` chunks -> ``VAD.feed()`` -> phrase queue;
* process thread: phrase -> STT -> MT -> TTS -> mixer -> playback queue;
* playback thread: mixed audio -> output device.

``run()`` blocks until :meth:`stop` or Ctrl+C, then drains the queues and
shuts the devices down. Engines can be injected (tests); by default they
are built from the config.
"""

from __future__ import annotations

import queue
import sys
import threading
import time
from typing import Any, Protocol

import numpy as np

from .config import AppConfig
from .mixer import mix

_FEED_CHUNK = 320  # 20 ms @ 16 kHz
_WRITE_CHUNK = 1024


class OutputDevice(Protocol):
    def open(self) -> None: ...

    def write(self, samples: np.ndarray) -> None: ...

    def close(self) -> None: ...


class _SoundDeviceOutput:
    """sounddevice OutputStream on ``device_name`` ("default" = system)."""

    def __init__(self, device_name: str) -> None:
        self.device_name = device_name
        self._stream: Any = None

    def open(self) -> None:
        try:
            import sounddevice as sd

            from .capture import resolve_device_index
        except ImportError as exc:
            raise RuntimeError(
                "sounddevice not installed (pip install -e '.[audio]')"
            ) from exc
        device: int | None = None
        if self.device_name != "default":
            device = resolve_device_index(sd.query_devices(), self.device_name, output=True)
        self._stream = sd.OutputStream(
            device=device, samplerate=16_000, channels=1, dtype="float32"
        )
        self._stream.start()

    def write(self, samples: np.ndarray) -> None:
        if self._stream is None:
            raise RuntimeError("output not open — call open() first")
        audio = np.asarray(samples, dtype=np.float32).reshape(-1)
        for start in range(0, len(audio), _WRITE_CHUNK):
            self._stream.write(audio[start : start + _WRITE_CHUNK].reshape(-1, 1))

    def close(self) -> None:
        if self._stream is not None:
            try:
                self._stream.stop()
            finally:
                self._stream.close()
                self._stream = None


class Pipeline:
    def __init__(
        self,
        config: AppConfig,
        *,
        capture: Any = None,
        vad: Any = None,
        stt: Any = None,
        mt: Any = None,
        tts: Any = None,
        output: Any = None,
    ) -> None:
        self.config = config
        self._capture = capture
        self._vad = vad
        self._stt = stt
        self._mt = mt
        self._tts = tts
        self._output: OutputDevice = output if output is not None else _SoundDeviceOutput(
            config.audio.output_device
        )
        self._stop = threading.Event()
        self._process_q: queue.Queue[np.ndarray | None] = queue.Queue()
        self._playback_q: queue.Queue[np.ndarray | None] = queue.Queue()
        self._error: Exception | None = None

    # -- engine construction (from config, lazy) -------------------------

    def _build_engines(self) -> None:
        cfg = self.config
        if self._capture is None:
            from .capture import BlackHoleCapture

            self._capture = BlackHoleCapture(cfg.audio.capture_device)
        if self._vad is None:
            from .vad import SileroVAD

            # Phrase window from config: sherpa-onnx finalizes a segment
            # once it exceeds this, bounding end-to-end latency.
            self._vad = SileroVAD(max_speech_duration=cfg.engine.chunk_seconds)
        if self._stt is None:
            if cfg.engine.stt == "mlx-whisper":
                from .stt import MLXWhisperSTT

                self._stt = MLXWhisperSTT(cfg.engine.stt_model)
            elif cfg.engine.stt == "faster-whisper":
                from .stt import FasterWhisperSTT

                self._stt = FasterWhisperSTT(cfg.engine.stt_model)
            else:
                raise ValueError(f"unknown engine.stt: {cfg.engine.stt!r}")
        if self._mt is None:
            if cfg.engine.mt == "argos":
                from .mt import ArgosTranslator

                self._mt = ArgosTranslator()
            elif cfg.engine.mt == "ollama":
                from .mt import OllamaTranslator

                self._mt = OllamaTranslator()
            else:
                raise ValueError(f"unknown engine.mt: {cfg.engine.mt!r}")
        if self._tts is None:
            if cfg.engine.tts == "piper":
                from .tts import PiperTTS

                self._tts = PiperTTS()
            else:
                raise ValueError(f"unknown engine.tts: {cfg.engine.tts!r}")

    # -- lifecycle --------------------------------------------------------

    def stop(self) -> None:
        self._stop.set()

    def run(self) -> None:
        """Run until :meth:`stop` or Ctrl+C. Raises on device errors."""
        self._build_engines()
        self._capture.open()  # clear error if BlackHole is missing
        self._vad.reset()
        try:
            self._output.open()
        except Exception:
            self._capture.close()
            raise
        self._stop.clear()
        self._error = None
        threads = [
            threading.Thread(target=self._capture_loop, name="capture", daemon=True),
            threading.Thread(target=self._process_loop, name="process", daemon=True),
            threading.Thread(target=self._playback_loop, name="playback", daemon=True),
        ]
        for thread in threads:
            thread.start()
        try:
            while not self._stop.is_set():
                time.sleep(0.05)
        except KeyboardInterrupt:
            self.stop()
        finally:
            self._shutdown(threads)
        if self._error is not None:
            raise self._error

    def _shutdown(self, threads: list[threading.Thread]) -> None:
        self.stop()
        # Drain in order: capture exits on the event; the process queue
        # must be emptied before the playback sentinel, otherwise the
        # sentinel can overtake a phrase still being processed.
        threads[0].join(timeout=5)  # capture
        self._process_q.put(None)
        threads[1].join(timeout=5)  # process
        self._playback_q.put(None)
        threads[2].join(timeout=5)  # playback
        self._output.close()
        self._capture.close()

    # -- workers ----------------------------------------------------------

    def _capture_loop(self) -> None:
        try:
            while not self._stop.is_set():
                chunk = self._capture.read(_FEED_CHUNK)
                for phrase in self._vad.feed(chunk):
                    self._process_q.put(phrase)
        except Exception as exc:  # surface in run(), not in the thread
            self._error = exc
            self.stop()

    def _process_loop(self) -> None:
        mixer_cfg = self.config.audio.mixer
        while True:
            phrase = self._process_q.get()
            if phrase is None:
                return
            try:
                transcript = self._stt.transcribe(phrase, self.config.source.language)
                if not transcript.text.strip():
                    continue
                translated = self._mt.translate(
                    transcript.text,
                    transcript.detected_language,
                    self.config.target.language,
                )
                if not translated.strip():
                    continue
                audio = self._tts.synthesize(
                    translated,
                    self.config.target.voice,
                    target_duration=(len(phrase) / 16_000)
                    if self.config.engine.tts_auto_speed
                    else None,
                    length_scale=self.config.engine.tts_length_scale,
                )
                self._playback_q.put(
                    mix(
                        phrase,
                        audio,
                        mixer_cfg.master,
                        mixer_cfg.source,
                        mixer_cfg.translation,
                    )
                )
            except Exception as exc:  # one bad phrase must not kill the pipeline
                print(f"pipeline: phrase skipped: {exc}", file=sys.stderr)

    def _playback_loop(self) -> None:
        while True:
            audio = self._playback_q.get()
            if audio is None:
                return
            self._output.write(audio)
