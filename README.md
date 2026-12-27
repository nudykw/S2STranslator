# S2STranslator

🇺🇦 [Українська версія](README.uk.md)

Real-time speech-to-speech translation for macOS (Apple Silicon): the
audio of any app (YouTube, VLC, Zoom, a browser…) is captured,
transcribed, translated and spoken back — locally, with no cloud API
keys.

```
capture → VAD → STT (Whisper) → translation → TTS → speakers
```

End-to-end latency: about 1.5–3 s. The original is muted by default;
the voice speaks the translation.

## Use the native app

Build it once:

```bash
cd native
brew install espeak-ng
./scripts/fetch_onnxruntime.sh
./scripts/build_app.sh        # → /Applications/S2STranslator.app
```

Then launch it and grant **Screen Recording & System Audio** in System
Settings (two lists on macOS 26). Models, translation packs and voices
download from inside the app on first use.

Target language: **Auto** follows the system language when its pack is
installed (otherwise `ru`, then `uk`); manual selection offers any
language with a translation pack and a voice. Config lives at
`~/Library/Application Support/S2STranslator/config.yaml` and is edited
from the app's Settings.

## Use the Python MVP

```bash
cd mvp
python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
```

The MVP needs BlackHole (virtual audio device) and targets only `ru` /
`uk`. Run it with `--run`.

## License

MIT — see [`LICENSE`](LICENSE). Third-party components (including one
GPL-3.0-or-later component, espeak-ng) are listed in
[`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
