# Audio: capture, routing, mixer

## Problem

macOS **cannot select an output device per app** (unlike input). So
"hearing only the translation" is a routing problem, not a single slider
setting.

## Capturing system audio

| Method | Driver? | Permission | Per-app? | When to use |
|---|---|---|---|---|
| BlackHole (virtual device) | yes, installed by the user | none | no (all system audio) | ✅ MVP |
| ScreenCaptureKit `capturesAudio` | no | Screen Recording | no (screen audio) | native stage, fallback |
| Core Audio Taps (macOS 14.4+) | no | Screen Recording | ✅ yes | native stage, per-app selection |

## MVP routing pattern (BlackHole)

```
[video player] ──► system output = BlackHole ──► [S2STranslator]
                                                       ├─► original: DROPPED (source=0)
                                                       └─► translation: Piper ──► speakers
```

While the app is not running, the system output is the regular speakers.
Starting the app = switching the output to BlackHole (a script/utility,
only with the user's confirmation, see AGENTS.md §4). If the app crashes,
all apps go silent until the output is restored. This is an acceptable
MVP compromise.

## Hearing the original at the same time: Multi-Output Device (recommended)

To send audio both to BlackHole (capture) and to headphones (live original),
create an aggregate output device in **Audio MIDI Setup**:

1. **Audio MIDI Setup** → **Audio** tab → `+` → **Multi-Output Device**.
2. Check **BlackHole 2ch** and the headphones/speakers in it (in the right
   order).
3. Make the Multi-Output Device the system output.

Capture does not change: BlackHole 2ch is still the input device, and
`audio.capture_device: BlackHole 2ch` still matches by substring. The
advantage: the original is heard without delay, and an S2STranslator crash
no longer mutes the system (the headphones stay in the aggregate). If
crackling appears, enable **drift correction** for the devices in the
aggregate settings.

**The volume slider disappears — this is normal.** An aggregate does not
expose the volume property (`kAudioDevicePropertyVolumeScalar` — verified
by a probe), so the system slider (menu bar / Control Center) does not
appear with it. Volume lives on the sub-devices: turn it on the AirPods
themselves (stems) or from the CLI helper `~/.local/bin/set_volume`
(source — `tools/set_volume.swift`):

```bash
set_volume "AirPods Pro #2" 0.8   # 0.0–1.0
```

The aggregate is created from the CLI by the helper `tools/make_multio.swift`
via `AudioHardwareCreateAggregateDevice` (the Audio MIDI Setup GUI is not
required):

```bash
swiftc -O tools/make_multio.swift -o /tmp/make_multio
/tmp/make_multio "BlackHole 2ch" "AirPods Pro #2"
```

The helper sets the aggregate as the system output itself and picks the
output sub-device by channel count (important: AirPods have separate
input/output objects — take the `:output` one).

**HFP 16 kHz trap.** If the default input is the AirPods microphone, the
AirPods switch to the headset profile (HFP) and deliver 16 kHz/1 channel —
the aggregate inherits 16 kHz. Fixed by switching the system input to the
built-in microphone (`tools/set_default_input.swift`), after which the
AirPods return to A2DP 48 kHz; set the aggregate to 48 kHz
(`tools/set_sample_rate.swift`). Check with `tools/probe_rates.swift` (or
`system_profiler SPAudioDataType`).

**Do not add extra subdevices to the aggregate** (`MacBook Pro Speakers`,
AirPods input) — the sound doubles/widens (5 outputs instead of 3).

**Stereo goes only to the first subdevice if `stacked=0`.** With
`stacked=0` the aggregate receives the sum of channels (4 out for two
stereo sub-devices), and stereo sound (YouTube) goes to channels 1–2 =
BlackHole, while the AirPods (3–4) stay silent. Fixed by
`kAudioAggregateDeviceIsStackedKey: 1` — the aggregate becomes
`in=0 out=2` and duplicates the same data to all sub-devices (which is
what the GUI Multi-Output Device does). Check with `--list-devices`: it
must show `in=0 out=2` (or `in=2 out=2` without extra channels).

## Mixer (3 sliders + voice)

Config: `audio.mixer.master`, `audio.mixer.source`,
`audio.mixer.translation`, all in `[0, 1]`. Semantics:

- `source` — original gain in the final mix. **Default 0.0** (original is
  dropped). `> 0` is allowed (e.g. quiet background), but then the user
  hears the original and the translation at the same time — warn in the UI.
- `translation` — synthesized translation gain.
- `master` — overall gain, applied last, after summing the two channels.

Formula (in `mvp/src/s2st/mixer.py`):

```
out = master * (source_gain * source_frame + translation_gain * translation_frame)
```

- Voice: `target.voice` — Piper voice id (`ru_RU-denis-medium`,
  `uk_UA-tetiana-medium`…). Validation: the voice prefix must match
  `target.language` (see `config.py`).
- `source.app` (config) — a Phase 2 stub: currently ignored (BlackHole
  captures all audio), it becomes a per-app filter in the native stage.

## Audio verification checklist

- [ ] `--list-devices` shows BlackHole (or a clear error without it).
- [ ] M2 smoke test: 10 s of capture written to WAV and audible.
- [ ] With `source: 0.0` the original is not heard, only the translation.
- [ ] Raising `master` does not clip (peak limit, see `mixer.py`).
- [ ] The app does not crash when BlackHole is absent — a clear error instead.
