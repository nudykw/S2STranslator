#!/usr/bin/env python3
"""Download Piper voices (ru/uk) from huggingface.co/rhasspy/piper-voices.

Usage:
    .venv/bin/python scripts/download_voices.py [voice ...]

With no arguments downloads the whole catalog; with arguments only the
named voices (e.g. `ru_RU-denis-medium`). Each voice needs two files:
`<voice>.onnx` and `<voice>.onnx.json` (the config PiperVoice.load reads).
Files land in `mvp/voices/` (gitignored). Existing non-empty files are
skipped.
"""

from __future__ import annotations

import sys
import urllib.request
from pathlib import Path

BASE = "https://huggingface.co/rhasspy/piper-voices/resolve/main"
VOICES_DIR = Path(__file__).resolve().parents[1] / "voices"

# voice id -> path inside the rhasspy/piper-voices repo.
# Catalog verified against the HF tree on 2026-12-26: ru voices exist
# only as `medium`; uk mykyta/oleksa/tetiana exist only as `high`.
CATALOG: dict[str, str] = {
    "ru_RU-denis-medium": "ru/ru_RU/denis/medium/ru_RU-denis-medium.onnx",
    "ru_RU-dmitri-medium": "ru/ru_RU/dmitri/medium/ru_RU-dmitri-medium.onnx",
    "ru_RU-irina-medium": "ru/ru_RU/irina/medium/ru_RU-irina-medium.onnx",
    "ru_RU-natasha-medium": "ru/ru_RU/natasha/medium/ru_RU-natasha-medium.onnx",
    "ru_RU-ruslan-medium": "ru/ru_RU/ruslan/medium/ru_RU-ruslan-medium.onnx",
    "uk_UA-lada-medium": "uk/uk_UA/lada/medium/uk_UA-lada-medium.onnx",
    "uk_UA-lada-x_low": "uk/uk_UA/lada/x_low/uk_UA-lada-x_low.onnx",
    "uk_UA-mykyta-high": "uk/uk_UA/mykyta/high/uk_UA-mykyta-high.onnx",
    "uk_UA-oleksa-high": "uk/uk_UA/oleksa/high/uk_UA-oleksa-high.onnx",
    "uk_UA-tetiana-high": "uk/uk_UA/tetiana/high/uk_UA-tetiana-high.onnx",
    "uk_UA-ukrainian_tts-medium": "uk/uk_UA/ukrainian_tts/medium/uk_UA-ukrainian_tts-medium.onnx",
}


def _download(url: str, dest: Path) -> None:
    print(f"  {dest.name} ...", flush=True)
    with urllib.request.urlopen(url, timeout=120) as response, open(dest, "wb") as out:
        while chunk := response.read(1 << 20):
            out.write(chunk)


def main(argv: list[str] | None = None) -> int:
    names = argv if argv is not None else list(CATALOG)
    unknown = [name for name in names if name not in CATALOG]
    if unknown:
        print(f"unknown voice(s): {unknown}; catalog: {sorted(CATALOG)}", file=sys.stderr)
        return 1
    VOICES_DIR.mkdir(parents=True, exist_ok=True)
    for name in names:
        repo_path = CATALOG[name][:-len(".onnx")]  # drop the .onnx suffix
        for suffix in (".onnx", ".onnx.json"):
            dest = VOICES_DIR / f"{name}{suffix}"
            if dest.is_file() and dest.stat().st_size > 0:
                print(f"skip {dest.name} (already present)")
                continue
            _download(f"{BASE}/{repo_path}{suffix}", dest)
    print(f"done: {len(names)} voice(s) in {VOICES_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
