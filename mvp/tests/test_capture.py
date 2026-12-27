"""Capture: device resolution and error handling (no audio hardware needed)."""

import sys

import pytest

from s2st.capture import BlackHoleCapture, resolve_device_index


def _device(name: str, inputs: int, outputs: int) -> dict:
    return {"name": name, "max_input_channels": inputs, "max_output_channels": outputs}


DEVICES = [
    _device("MacBook Pro Microphone", 1, 0),
    _device("MacBook Pro Speakers", 0, 2),
    _device("BlackHole 2ch", 2, 0),
]


def test_resolve_device_by_substring_case_insensitive():
    assert resolve_device_index(DEVICES, "blackhole") == 2
    assert resolve_device_index(DEVICES, "BlackHole 2ch") == 2


def test_resolve_device_skips_output_only():
    # "speakers" is output-only; a substring match must not pick it.
    with pytest.raises(RuntimeError, match="not found"):
        resolve_device_index(DEVICES, "Speakers")


def test_resolve_device_missing_lists_inputs():
    with pytest.raises(RuntimeError) as excinfo:
        resolve_device_index(DEVICES, "NoSuchDevice")
    message = str(excinfo.value)
    assert "MacBook Pro Microphone" in message
    assert "BlackHole 2ch" in message
    assert "MacBook Pro Speakers" not in message


def test_read_before_open_is_clear_error():
    with pytest.raises(RuntimeError, match="not open"):
        BlackHoleCapture("BlackHole 2ch").read(160)


def test_open_without_sounddevice_is_clear_error(monkeypatch):
    monkeypatch.setitem(sys.modules, "sounddevice", None)
    with pytest.raises(RuntimeError, match="sounddevice not installed"):
        BlackHoleCapture("BlackHole 2ch").open()
