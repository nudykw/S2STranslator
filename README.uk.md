# S2STranslator

🇬🇧 [English version](README.md)

Переклад мовлення в мовлення для macOS (Apple Silicon) у реальному часі:
аудіо будь-якої програми (YouTube, VLC, Zoom, браузер…) перехоплюється,
розпізнається, перекладається та озвучується — локально, без обов'язкових
ключів до хмарних API.

```
захват → VAD → STT (Whisper) → переклад → TTS → колонки
```

Затримка: приблизно 1.5–3 с. Оригінал заглушено за замовчуванням;
голос озвучує переклад.

## Нативний застосунок

Збирається один раз:

```bash
cd native
brew install espeak-ng
./scripts/fetch_onnxruntime.sh
./scripts/build_app.sh        # → /Applications/S2STranslator.app
```

Далі запустіть його та надайте дозвіл **Запис екрана та системного
звуку** у Системних налаштуваннях (у macOS 26 — два списки). Моделі,
пакети перекладу та голоси завантажуються зсередини застосунку за
першого використання.

Мова перекладу: **Авто** слідує за мовою системи, якщо її пакет
встановлено (інакше `ru`, потім `uk`); вручну доступна будь-яка мова,
для якої є пакет перекладу та голос. Конфіг лежить у
`~/Library/Application Support/S2STranslator/config.yaml` і
редагується у Налаштуваннях застосунку.

## Python MVP

```bash
cd mvp
python3.14 -m venv .venv && .venv/bin/pip install -e '.[audio,stt,mt,tts,dev]'
.venv/bin/python -m s2st --config config.example.yaml --check
```

MVP потребує BlackHole (віртуальне аудіопристрою) і підтримує лише
`ru` / `uk`. Запуск — з `--run`.

## Ліцензія

MIT — див. [`LICENSE`](LICENSE). Треті сторони (у тому числі один
компонент GPL-3.0-or-later, espeak-ng) перелічені в
[`THIRD_PARTY_LICENSES.md`](THIRD_PARTY_LICENSES.md).
