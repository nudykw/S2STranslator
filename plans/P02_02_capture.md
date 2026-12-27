# P02_02: Capture

## Goal

Capture app audio via Core Audio Taps (no driver), fallback to
ScreenCaptureKit (whole system), last resort — BlackHole (guide only).
Decisions recorded in the P02_02 grill (2026-12-26).

## Inputs

* [`docs/audio.md`](../docs/audio.md) — capture method comparison.
* [`P02_01_language_structure.md`](P02_01_language_structure.md) — D11,
  Taps → ScreenCaptureKit → BlackHole priority.

## Implementation steps

1. **Core Audio Taps (primary, macOS 14.2+).** One tap on one selected
   app (exclusive). Picker — running apps with audio + "All apps"
   (system tap) by default; the list refreshes when the picker opens.
   When the selected app closes — pause and notify "App closed — choose
   another", without silent switching.
2. **ScreenCaptureKit (fallback).** System audio only, no window/app
   choice and no system picker (direct display filter). Needed when
   Taps are unavailable/rejected.
3. **Permissions.** One "Screen Recording & System Audio" card:
   explanation + deep-link button to System Settings + "verified",
   re-checking the status. The exact settings item and check API are
   fixed in the smoke test.
4. **BlackHole (last resort, guide only).** Instructions + link to the
   official site / `brew install --cask blackhole-2ch` + "check again"
   (check against the CoreAudio device list). Auto-install and
   auto-configuring the input — never; only a deep-link to the audio
   settings and a check button. A Multi-Output aggregate is not needed
   (output goes directly to the chosen device).
5. ✅ Format at the capture boundary: mono @ 16 kHz (for Whisper), as in
   the MVP. Normalization (downmix + resample) — `MonoResampler`
   (AVAudioConverter).

## Implementation status (2026-12-26)

* ✅ `AppAudioSource.swift` — list of processes with audio (Core Audio
  process objects, filter `kAudioProcessPropertyIsRunningOutput`):
  verified live on the test player (pid visible in `list-apps`).
* ✅ `CoreAudioTapsCapture.swift` — tap (per-app
  `stereoMixdownOfProcesses` or `stereoGlobalTapButExcludeProcesses`) →
  private aggregate device → IOProc → `MonoResampler` → `SampleQueue`.
  Without permission it gives `CaptureError.permissionDenied` with text
  on where to go (verified).
* ✅ `ScreenCaptureAudioCapture.swift` — fallback via ScreenCaptureKit
  (`capturesAudio`, 48 kHz stereo, 2×2 video, no picker).
* ✅ `SystemPermissions` — `CGPreflightScreenCaptureAccess` + deep-link
  `Privacy_ScreenCapture`.
* ✅ **Live 10 s smoke done** (2026-12-26, after granting WezTerm the
  "Screen Recording & System Audio" permission): global tap — 160000
  samples, rms 0.037, peak 0.255; STT of the recording gave correct
  Russian text.
* ✅ **Per-app tap verified**: `s2st capture --pid <pid>` → rms 0.037,
  peak 0.251, text correct. **Trap:** `CATapDescription.isExclusive = true`
  gives pure zeros (silence) — must be `false`.
* ✅ **ScreenCaptureKit fallback verified**: 3 s capture → WAV, STT text
  correct (`asbd 48k/2ch, non-interleaved, 2 buffers`). **Trap:**
  `CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer` requires
  `bufferListSizeNeededOut` (40 bytes), otherwise -12737
  (ArrayTooSmall); a blocking `semaphore.wait()` in an async context
  hung SCKit — `AudioCapture.start/stop` made async.
* Environment note: the system default output is the aggregate
  `S2STrabslator Multi-Output`, and the AirPods are off → `afplay` fails
  (-10875). For the smoke test `s2st play --file ... --device "MacBook Pro Speakers"`
  was added (plays to an explicit device, does not change system settings).

## Tests

| Test | Type | Description | Status |
|---|---|---|---|
| Smoke: 10 s capture | manual | rms 0.037, peak 0.255, STT text correct | ✅ |
| Per-app (Taps) | manual | `--pid`: rms 0.037, text correct | ✅ |
| ScreenCaptureKit fallback | manual | 3 s, STT text correct | ✅ |
| Apps with audio list | manual | `list-apps` sees the playing process | ✅ |
| Without permission | manual | Clear error + deep-link | ✅ |
| 48k→16k resampler | unit | `MonoResamplerTests` | ✅ |

## Acceptance criteria

1. ✅ Capture works without BlackHole (Taps / ScreenCaptureKit).
2. ✅ Per-app selection available via Core Audio Taps.
3. ✅ Without permission — a clear error and a deep-link to settings.
4. ✅ Format at the capture boundary — mono @ 16 kHz.

**Left for P02_06 (UI):** permission card with a jump button, app
picker, BlackHole guide — currently this is the CLI probe.

## Git

| Commit | Hash | Message |
|---|---|---|
| — | — | P02_02: Core Audio Taps / ScreenCaptureKit capture |

---

## Links

* [Phase 2 Overview](P02_phase_native.md)
* [Architecture plan](0000_main.md)
* [Roadmap](../docs/roadmap.md)
* [README](../README.md)
* [Audio](../docs/audio.md)
