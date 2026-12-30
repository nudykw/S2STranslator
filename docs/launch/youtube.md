# YouTube upload — S2STranslator demo (46 s)

**Uploaded:** https://youtu.be/nFNmHwBXet0 (Unlisted) — 2026-12-30, linked from README.md /
README.uk.md.

File: [`../demo/demo.mp4`](../demo/demo.mp4) (1280×720, H.264 + AAC, 885 KB,
46 s). Upload as **Unlisted** (enough to link from README/HN/PH), language
English, category Science & Technology, not made for kids. Thumbnail:
[`../social-preview.png`](../social-preview.png).

Once the video has a YouTube link, add it to README.md / README.uk.md
next to the GIF (the local `docs/demo/demo.mp4` stays in the repo too).

## Titles (pick one)

- S2STranslator — hear any macOS app translated out loud, on-device (46 s demo)
- S2STranslator demo: real-time speech-to-speech translation for any macOS app
- Real-time voice translation for any macOS app — S2STranslator demo (local,
  no virtual audio driver)

## Description (EN, for copy-paste)

```text
S2STranslator is a native macOS menu-bar app (Apple Silicon, MIT) that takes
the audio of any app, translates it on-device and speaks the translation out
loud — no virtual audio driver, no mandatory cloud key.

In this 46-second demo an English voice plays and the menu-bar popover shows
the live transcript and the Russian translation, produced on this Mac:
TinyASR speech recognition → Apple Translation → Piper neural voice, about
1.5–3 seconds behind. Then the Voice setup wizard shows the three output
modes — system voice, Piper neural voice, or optional cloud speech-to-speech
(Gemini Live Translate: API key required, and NOT anonymous — all captured
audio goes to Google's cloud). Everything shown here runs in the local
cascade mode.

Notes (so the demo is not taken for more than it is):
• The demo source is a synthesized English voice (macOS `say`), not a
  YouTube video.
• The single audio track is rendered by the same pipeline
  (`s2st say --engine piper`; source via macOS `say`), not recorded from
  the speakers: the English original plays quietly (volume 0.28) under
  the noticeably louder Russian translated voice (~8 dB louder, limited
  to -1 dBFS). NOTE: the YouTube upload from 2026-12-30 was made before
  this balance change (it has the older mix with the original at 0.55
  and the translation unboosted).
• Speech recognition is real and live: TinyASR occasionally mis-hears a word
  (e.g. "Russianism").
• Not shown: WhisperKit ("Best quality" STT), the cloud direct mode, and
  other apps' audio per-app capture (the demo captures all system audio).

Requirements: macOS 15+, Apple Silicon, free & open source (MIT).
Download: https://github.com/nudykw/S2STranslator/releases/latest
Source and README: https://github.com/nudykw/S2STranslator

What it does not do yet: Windows/Linux, two-way meeting interpretation;
file mode and subtitles are on the roadmap.

Chapters:
0:00 Intro
0:03 Live on-device translation (menu-bar popover)
0:27 Voice setup wizard — three output modes
0:39 Summary and apply
```

## Description (UK, alternative)

```text
S2STranslator — нативна програма для рядка меню macOS (Apple Silicon, MIT),
яка бере звук будь-якої програми, перекладає його на пристрої й озвучує
переклад уголос — без віртуального аудіодрайвера і без обов'язкового
хмарного ключа.

У цьому 46-секундному демо лунає англійський голос, а попап у рядку меню
показує живий транскрипт і російський переклад, зроблені на цьому Mac:
TinyASR → Apple Translation → Piper, приблизно на 1.5–3 секунди позаду.
Далі майстер налаштування озвучки показує три режими виводу: системний
голос, нейроголос Piper або опційний хмарний голос у голос (Gemini Live
Translate: потрібен API-ключ і це НЕ анонімно — увесь захоплений звук
надсилається в хмару Google). Усе у відео працює в локальному каскадному
режимі.

Примітки: джерело — синтезований англійський голос (macOS `say`); аудіодоріжка
зрендерена тим самим TTS-пайплайном (`s2st say --engine piper`), а не записана
з динаміків; розпізнавання справжнє й живе (TinyASR іноді помиляється у
словах); не показані WhisperKit, хмарний режим і захват окремої програми.

Потрібно: macOS 15+, Apple Silicon. Безкоштовно, MIT.
Завантажити: https://github.com/nudykw/S2STranslator/releases/latest
Код і README: https://github.com/nudykw/S2STranslator

Чого ще немає: Windows/Linux, двосторонній переклад зустрічей; режим файлів
і субтитри — у дорожній карті.

Розділи:
0:00 Вступ
0:03 Живий переклад на пристрої (попап у рядку меню)
0:27 Майстер налаштування озвучки — три режими
0:39 Підсумок і застосування
```

## Tags

`macOS, Apple Silicon, speech-to-speech, real-time translation, on-device,
local-first, menu bar app, SwiftUI, Core Audio Taps, TinyASR, WhisperKit,
Apple Translation, Piper TTS, Russian, Ukrainian, open source`

## After upload

1. Put the YouTube link into `README.md` and `README.uk.md` (next to the
   GIF / demo line), and into the `v0.3.0` release notes if you attach it.
2. Keep the local `docs/demo/demo.mp4` in the repository.
