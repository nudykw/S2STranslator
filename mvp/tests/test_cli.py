"""CLI exit-code semantics (P01_01): --check exits 0 iff config is valid.

The environment report is informational only — missing BlackHole/piper
must not change the exit code (AGENTS.md §4, P00_03 acceptance).
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import yaml

EXAMPLE = Path(__file__).resolve().parents[1] / "config.example.yaml"


def _run(*argv: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, "-m", "s2st", *argv],
        capture_output=True,
        text=True,
        timeout=60,
    )


def test_check_valid_config_exits_zero():
    result = _run("--config", str(EXAMPLE), "--check")
    assert result.returncode == 0
    assert "config OK" in result.stdout


def test_check_invalid_config_exits_one(tmp_path: Path):
    bad = tmp_path / "bad.yaml"
    bad.write_text(yaml.safe_dump({"target": {"language": "de", "voice": "de_DE-x"}}),
                   encoding="utf-8")
    result = _run("--config", str(bad), "--check")
    assert result.returncode == 1
    assert "config error" in result.stderr
