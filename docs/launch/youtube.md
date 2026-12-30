# YouTube upload — S2STranslator demo (46 s)

**Uploaded:** https://youtu.be/KyoedkkuXUk (Unlisted, re-upload with the final
single-track audio balance) — 2026-12-30, linked from README.md / README.uk.md.
The earlier upload (youtu.be/nFNmHwBXet0) had the old mix and is superseded.

File: [`../demo/demo.mp4`](../demo/demo.mp4) (1280×720, H.264 + AAC, 885 KB,
46 s). Upload as **Unlisted** (enough to link from README/HN/PH), language
English, category Science & Technology, not made for kids. Thumbnail:
[`../social-preview.png`](../social-preview.png).

Once the video has a YouTube link, add it to README.md / README.uk.md
next to the GIF (the local `docs/demo/demo.mp4` stays in the repo too).

## Title (pick one)

1. **Hear any macOS app translated out loud — S2STranslator (46 s demo)**
2. S2STranslator: real-time voice translation for any Mac app, on-device
3. Any macOS app, translated out loud: S2STranslator demo

Ukrainian alternative: **Будь-який застосунок macOS — переклад уголос:
S2STranslator (демо, 46 с)**

## Description (EN)

```text
S2STranslator is a native macOS menu-bar app (Apple Silicon, MIT) that
takes the audio of any app, translates it on-device and speaks the
translation out loud — no virtual audio driver, no mandatory cloud key.

In this 46-second demo an English voice plays and the menu-bar popover
shows the live transcript and the Russian translation, produced on this
Mac: TinyASR → Apple Translation → Piper neural voice, about 1.5–3 s
behind. Then the Voice setup wizard shows the three output modes:
system voice, Piper neural voice, or optional cloud speech-to-speech
(Gemini Live Translate — requires an API key and is NOT anonymous: all
captured audio goes to Google's cloud). Everything in the video runs in
the local cascade mode.

Honest notes:
• The original English is a synthesized voice (macOS `say`), not a
  YouTube video, and it plays quietly under the louder Russian voice.
• The audio is rendered by the same pipeline (`s2st say --engine piper`),
  not recorded from the speakers — the app mutes the original by default.
• Speech recognition is live and real: TinyASR occasionally mis-hears a
  word (e.g. "Russianism").
• Not shown: WhisperKit ("Best quality" STT), the cloud direct mode, and
  per-app capture.

Requirements: macOS 15+, Apple Silicon. Free and open source (MIT).
Download: https://github.com/nudykw/S2STranslator/releases/latest
Source and full README: https://github.com/nudykw/S2STranslator

Not done yet: Windows/Linux, two-way meeting interpretation; file mode
and subtitles are on the roadmap.

Chapters:
0:00 Intro
0:03 Live on-device translation (menu-bar popover)
0:27 Voice setup wizard — three output modes
0:39 Summary and apply
```

## Description (UK)

```text
S2STranslator — нативна програма для рядка меню macOS (Apple Silicon,
MIT), яка бере звук будь-якої програми, перекладає його на пристрої й
озвучує переклад уголос — без віртуального аудіодрайвера і без
обов'язкового хмарного ключа.

У цьому 46-секундному демо лунає англійський голос, а попап у рядку
меню показує живий транскрипт і російський переклад, зроблені на цьому
Mac: TinyASR → Apple Translation → Piper, приблизно на 1.5–3 секунди
позаду. Далі майстер налаштування озвучки показує три режими:
системний голос, нейроголос Piper або опційний хмарний голос у голос
(Gemini Live Translate — потрібен API-ключ і це НЕ анонімно: увесь
захоплений звук іде в хмару Google). Усе у відео працює в локальному
каскадному режимі.

Чесно про демо: англійський оригінал — синтезований голос (macOS
`say`), грає тихо під гучнішим російським перекладом; аудіо зрендерене
тим самим пайплайном (`s2st say --engine piper`), а не записане з
динаміків; розпізнавання справжнє й живе (TinyASR іноді помиляється);
не показані WhisperKit, хмарний режим і захват окремої програми.

Потрібно: macOS 15+, Apple Silicon. Безкоштовно, MIT.
Завантажити: https://github.com/nudykw/S2STranslator/releases/latest
Код і README: https://github.com/nudykw/S2STranslator

Чого ще немає: Windows/Linux, двосторонній переклад зустрічей; режим
файлів і субтитри — у дорожній карті.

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
