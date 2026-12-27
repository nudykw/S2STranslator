"""CLI: validate config and inspect the audio environment.

``--check`` must work without BlackHole and without sounddevice installed —
it reports what is missing instead of crashing. The actual pipeline is
implemented in ``pipeline.py`` (P01_02–P01_07).
"""

from __future__ import annotations

import argparse
import shutil
import sys
from dataclasses import asdict
from pathlib import Path

import yaml

from .config import AppConfig, ConfigError, load_config

_VOICES_DIR = Path(__file__).resolve().parents[2] / "voices"


def _load_or_die(path: str) -> AppConfig | None:
    try:
        return load_config(path)
    except ConfigError as exc:
        print(f"config error: {exc}", file=sys.stderr)
        return None


def _check_env(cfg: AppConfig) -> list[tuple[bool, str]]:
    """Environment report. Never raises; every item is informational."""
    report: list[tuple[bool, str]] = []
    try:
        import sounddevice as sd  # noqa: F401
    except ImportError:
        report.append((False, "sounddevice not installed (pip install -e '.[audio]')"))
        report.append((False, f"capture device {cfg.audio.capture_device!r} not verified"))
    else:
        try:
            devices = sd.query_devices()
        except Exception as exc:  # CoreAudio unavailable, etc.
            report.append((False, f"could not query audio devices: {exc}"))
        else:
            names = [str(d.get("name", "")) for d in devices]
            found = any(cfg.audio.capture_device.lower() in n.lower() for n in names)
            report.append((
                found,
                f"capture device {cfg.audio.capture_device!r} "
                + ("found" if found else "NOT FOUND — install BlackHole / check the name"),
            ))
    report.append((
        shutil.which("piper") is not None,
        "piper binary in PATH" if shutil.which("piper") else "piper binary missing (P01_06)",
    ))
    voice_file = _VOICES_DIR / f"{cfg.target.voice}.onnx"
    report.append((
        voice_file.is_file(),
        f"voice file {voice_file} present"
        if voice_file.is_file()
        else f"voice file missing: {voice_file} (P01_06: download voices)",
    ))
    if cfg.engine.mt == "argos":
        try:
            import argostranslate.package
        except ImportError:
            report.append((False, "argostranslate not installed (pip install -e '.[mt]')"))
        else:
            pairs = {
                (pkg.from_code, pkg.to_code)
                for pkg in argostranslate.package.get_installed_packages()
            }
            ok = any(dst == cfg.target.language for _, dst in pairs)
            report.append((
                ok,
                f"Argos pairs to {cfg.target.language!r} installed"
                if ok else f"no Argos pair to {cfg.target.language!r} installed "
                f"(installed: {sorted(pairs) or 'none'})",
            ))
    return report


def _cmd_check(cfg: AppConfig) -> int:
    print(f"config OK: source={cfg.source.language} -> target={cfg.target.language} "
          f"(voice={cfg.target.voice})")
    print(f"mixer: master={cfg.audio.mixer.master} source={cfg.audio.mixer.source} "
          f"translation={cfg.audio.mixer.translation}")
    print(f"engines: stt={cfg.engine.stt}/{cfg.engine.stt_model} mt={cfg.engine.mt} tts={cfg.engine.tts}")
    print("\nenvironment:")
    for ok, message in _check_env(cfg):
        print(f"  {'OK ' if ok else 'MISS'} {message}")
    return 0


def _cmd_list_devices() -> int:
    try:
        import sounddevice as sd
    except ImportError:
        print("sounddevice not installed (pip install -e '.[audio]')", file=sys.stderr)
        return 1
    try:
        for idx, device in enumerate(sd.query_devices()):
            kind = "input" if device["max_input_channels"] > 0 else "output"
            print(f"{idx}: [{kind}] {device['name']} "
                  f"(in={device['max_input_channels']} out={device['max_output_channels']})")
    except Exception as exc:
        print(f"could not query audio devices: {exc}", file=sys.stderr)
        return 1
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="s2st", description="S2STranslator MVP — real-time speech translation (ru/uk)"
    )
    parser.add_argument("--config", default="config.example.yaml",
                        help="path to YAML config (default: config.example.yaml)")
    parser.add_argument("--check", action="store_true",
                        help="validate config and report environment")
    parser.add_argument("--list-devices", action="store_true",
                        help="list CoreAudio devices via sounddevice")
    parser.add_argument("--print-config", action="store_true",
                        help="print the effective config as YAML")
    parser.add_argument("--run", action="store_true",
                        help="run the pipeline (stop with Ctrl+C)")
    args = parser.parse_args(argv)

    if args.list_devices:
        return _cmd_list_devices()

    cfg = _load_or_die(args.config)
    if cfg is None:
        return 1
    if args.print_config:
        print(yaml.safe_dump(asdict(cfg), sort_keys=False, allow_unicode=True))
        return 0
    if args.check:
        return _cmd_check(cfg)
    if args.run:
        from .pipeline import Pipeline

        print("starting pipeline (Ctrl+C to stop) ...")
        try:
            Pipeline(cfg).run()
        except Exception as exc:
            print(f"pipeline error: {exc}", file=sys.stderr)
            return 1
        print("pipeline stopped")
        return 0
    print("config valid. Start with --run, or inspect with --check/--print-config.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
