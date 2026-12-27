#!/usr/bin/env python3
"""Fill missing locales in App/Resources/Localizable.xcstrings.

Auto-translates draft UI strings for the most popular languages
(decision P02_06 / Q12-Q13). Translation source is the Russian key.
Uses the public Google Translate endpoint at development time only —
the app itself stays local-first (no network at runtime).

Usage: python3 scripts/localize.py [locale ...]
       (default: de fr es pt zh-Hans ja)
"""
import json, sys, time, urllib.parse, urllib.request, os

PATH = os.path.join(os.path.dirname(__file__), "..", "App", "Resources", "Localizable.xcstrings")
DEFAULT_LOCALES = ["de", "fr", "es", "pt", "zh-Hans", "ja"]


def translate(text: str, target: str) -> str:
    query = urllib.parse.urlencode(
        {"client": "gtx", "sl": "ru", "tl": target, "dt": "t", "q": text}
    )
    url = "https://translate.googleapis.com/translate_a/single?" + query
    req = urllib.request.Request(url, headers={"User-Agent": "s2st-localize/1.0"})
    with urllib.request.urlopen(req, timeout=20) as response:
        payload = json.load(response)
    return "".join(part[0] for part in payload[0] if part and part[0])


def main() -> None:
    locales = sys.argv[1:] or DEFAULT_LOCALES
    with open(PATH, encoding="utf-8") as f:
        doc = json.load(f)
    strings = doc["strings"]
    total = 0
    for key, entry in sorted(strings.items()):
        localizations = entry.setdefault("localizations", {})
        for locale in locales:
            if locale in localizations:
                continue
            try:
                value = translate(key, locale)
            except Exception as error:  # noqa: BLE001
                print(f"  ! {locale}: {key[:40]!r}: {error}", file=sys.stderr)
                continue
            localizations[locale] = {
                "stringUnit": {"state": "translated", "value": value}
            }
            total += 1
            time.sleep(0.15)
    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False, indent=2)
    print(f"translated {total} strings into {', '.join(locales)}")


if __name__ == "__main__":
    main()
