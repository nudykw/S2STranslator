# S2STranslator

🇬🇧 [English version](README.md)

Переклад мовлення в мовлення для macOS (Apple Silicon) у реальному часі:
аудіо будь-якої програми (YouTube, VLC, Zoom, браузер…) перехоплюється,
розпізнається, перекладається та озвучується — локально, без обов'язкових
ключів до хмарних API.

```
захват → VAD → STT (Whisper) → переклад → TTS → мікшер → колонки
```

Виміряна затримка на Apple Silicon: **1.4–2.4 с**.

## Статус

- **Фаза 1 — Python MVP** (`mvp/`): ✅ завершено. Захват через BlackHole,
  Silero VAD (sherpa-onnx), mlx-whisper STT, Argos Translate, Piper TTS.
  Цільові мови обмежені `ru` / `uk`.
- **Фаза 2 — нативний застосунок Swift** (`native/`): ✅ завершено та
  прийнято. Програма в рядку меню, захват через Core Audio Taps /
  ScreenCaptureKit, WhisperKit STT, Apple Translation, AVSpeechSynthesizer
  + Piper TTS, локалізація через String Catalog (9 мов). Цільові мови
  динамічні: **Авто** обирає мову системи, якщо її пакет перекладу
  встановлено (інакше `ru`, потім `uk`); вручну доступна будь-яка мова,
  для якої є і пакет перекладу, і голос TTS.
- **Фаза 3 — покращення** (`plans/P03_*`): Piper TTS як альтернативний
  двигун у нативному застосунку ✅; решта — за запитом.

## Швидкий старт (нативний застосунок)

```bash
cd native
./scripts/build_app.sh        # xcodegen → xcodebuild → підпис → /Applications
```

Потрібно: macOS 15+, Apple Silicon, Xcode, `brew install espeak-ng` та
збірка ONNX Runtime, яку один раз завантажує
`native/scripts/fetch_onnxruntime.sh` (MIT, у репозиторій не комітиться).
За першого запуску надайте дозвіл **Запис екрана та системного звуку**
у Системних налаштуваннях (у macOS 26 — два списки) — застосунок проведе
крізь це. Моделі, пакети перекладу та голоси завантажуються зсередини
застосунку; у бандл входить лише код.

## Швидкий старт (Python MVP)

```bash
cd mvp
python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
```

## Структура

- `native/` — Swift-пакет `S2STCore` (протоколи, движки, пайплайн) + CLI
  `s2st` + програма в рядку меню (`native/App/`, збирається через
  xcodegen). Деталі — `native/README.md`.
- `mvp/` — Python MVP: конфіг, інтерфейси движків, мікшер, тести.
  Деталі — `mvp/README.md`.
- `plans/` — плани фаз і задач (`P{NN}_{TT}_*.md`), головний архітектурний
  план `0000_main.md` та живий статус `plans/status_current.md`.
  Роадмап: `docs/roadmap.md`.
- `docs/` — дослідження та матриці движків: `research.md`, `engines.md`,
  `audio.md`.
- `tools/` — невеликі Swift-помічники (агрегатний пристрій виведення,
  керування гучністю).
- `AGENTS.md` — інструкції для AI-агентів, що працюють у цій папці.

## Ключові рішення

- **Local-first:** жодних обов'язкових хмарних ключів чи API. Лише Apple
  Translation, WhisperKit і локальні голоси; хмара — опціональний fallback
  у MVP (Ollama).
- **Оригінал заглушено за замовчуванням** (`audio.mixer.source: 0.0`) —
  подвійний звук це баг, а не функція.
- **Движки за протоколами** в обох реалізаціях; движок обирається
  конфігом (`engine.*`), а не хардкодом.
- **Конфіг — єдине джерело правди** — YAML, 1:1 сумісний між MVP і
  нативним застосунком (`~/Library/Application Support/S2STranslator/config.yaml`
  для застосунку).
- **Без пісочниці, ad-hoc підпис** наразі; підписана/нотарізованна
  збірка — наступний крок.

## Ліцензії

Власний код цього репозиторію поширюється за **ліцензією MIT** (`LICENSE`).

Треті сторони перелічені в [`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
Один виняток варто знати: нативний двигун Piper TTS при збірці динамічно
лінкує **espeak-ng** (GPL-3.0-or-later), тому зібраний `.app`, що його
містить, поширюється за умовами GPLv3 для цього компонента (той самий
підхід, що й у вихідного проекту Piper). Голоси Piper — CC-BY-SA 4.0 і
**не включені** — завантажуйте їх самостійно (див.
`mvp/scripts/download_voices.py`).
