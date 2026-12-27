"""Mixer math tests (pure functions, no audio hardware needed)."""

import numpy as np
import pytest

from s2st.mixer import mix


def test_source_muted_by_default():
    out = mix(np.ones(4, dtype=np.float32), np.ones(4, dtype=np.float32),
              master=1.0, source_gain=0.0, translation_gain=1.0)
    np.testing.assert_array_equal(out, np.ones(4, dtype=np.float32))


def test_master_applied_last():
    out = mix(np.ones(2, dtype=np.float32), np.ones(2, dtype=np.float32),
              master=0.5, source_gain=0.5, translation_gain=0.5)
    np.testing.assert_array_equal(out, np.full(2, 0.5, dtype=np.float32))


def test_shorter_frame_padded_with_zeros():
    out = mix(np.ones(2, dtype=np.float32), np.ones(4, dtype=np.float32),
              master=1.0, source_gain=0.5, translation_gain=0.5)
    np.testing.assert_array_equal(out, np.array([1.0, 1.0, 0.5, 0.5], dtype=np.float32))


def test_clips_to_full_scale():
    out = mix(np.ones(1, dtype=np.float32), np.ones(1, dtype=np.float32),
              master=1.0, source_gain=1.0, translation_gain=1.0)
    assert out[0] == 1.0


def test_invalid_gain_rejected():
    with pytest.raises(ValueError):
        mix(np.ones(1, dtype=np.float32), np.ones(1, dtype=np.float32),
            master=1.2, source_gain=0.0, translation_gain=1.0)
