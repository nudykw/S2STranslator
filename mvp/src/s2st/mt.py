"""Machine translation: offline only (local-first, AGENTS.md §2).

MVP default is Argos Translate (ru/uk pairs). The Ollama LLM backend is a
fallback selected by ``engine.mt: ollama`` — never a hard requirement.
The pipeline resolves ``"auto"`` to the language detected by STT before
calling ``translate``.

Argos notes (verified 2026-12-26):

* Direct pairs exist only for ``en->ru`` / ``en->uk``; for other source
  languages (e.g. ``de``) translate via an English pivot
  (``de->en->ru``) when both legs are installed.
* Sentence segmentation must use MiniSBD, not stanza: stanza loads its
  checkpoint with ``torch.load`` and breaks on torch >= 2.6
  (``weights_only=True`` default). Force
  ``argostranslate.settings.chunk_type = MINISBD`` before translating.
"""

from __future__ import annotations

import json
import urllib.error
import urllib.request
from typing import Protocol


class Translator(Protocol):
    def translate(self, text: str, src_lang: str, dst_lang: str) -> str:
        """Translate ``text`` from ``src_lang`` to ``dst_lang`` (ru/uk only for dst)."""
        ...


def _installed_pairs() -> set[tuple[str, str]]:
    import argostranslate.package

    return {
        (pkg.from_code, pkg.to_code)
        for pkg in argostranslate.package.get_installed_packages()
    }


class ArgosTranslator:
    """argostranslate with English pivot for missing direct pairs."""

    def __init__(self) -> None:
        self._pairs: set[tuple[str, str]] | None = None

    def _refresh_pairs(self) -> set[tuple[str, str]]:
        self._pairs = _installed_pairs()
        return self._pairs

    def translate(self, text: str, src_lang: str, dst_lang: str) -> str:
        if src_lang == dst_lang:
            return text
        try:
            import argostranslate.settings
            import argostranslate.translate
        except ImportError as exc:
            raise RuntimeError(
                "argostranslate not installed (pip install -e '.[mt]')"
            ) from exc
        # Must be set before the first translation: stanza's torch.load
        # breaks on torch >= 2.6, MiniSBD needs no model at all.
        argostranslate.settings.chunk_type = (
            argostranslate.settings.ChunkType.MINISBD
        )

        pairs = self._pairs if self._pairs is not None else self._refresh_pairs()
        if (src_lang, dst_lang) in pairs:
            return argostranslate.translate.translate(text, src_lang, dst_lang)
        if src_lang != "en" and (src_lang, "en") in pairs and ("en", dst_lang) in pairs:
            return argostranslate.translate.translate(
                argostranslate.translate.translate(text, src_lang, "en"),
                "en",
                dst_lang,
            )
        raise RuntimeError(
            f"Argos pair {src_lang}->{dst_lang} not installed "
            f"(installed: {sorted(pairs)}). Install it with "
            f"argostranslate.package.install_package_for_language_pair."
        )


class OllamaTranslator:
    """Fallback only (``engine.mt: ollama``): translate via a local LLM.

    Never a hard requirement — raises a clear error when Ollama is not
    reachable, instead of producing a half-translated sentence.
    """

    _NAME = {"ru": "Russian", "uk": "Ukrainian"}

    def __init__(self, model: str = "qwen2.5:7b", base_url: str = "http://localhost:11434") -> None:
        self.model = model
        self.base_url = base_url.rstrip("/")

    def translate(self, text: str, src_lang: str, dst_lang: str) -> str:
        if src_lang == dst_lang:
            return text
        target = self._NAME.get(dst_lang)
        if target is None:
            raise RuntimeError(f"OllamaTranslator: unsupported target language {dst_lang!r}")
        payload = json.dumps(
            {
                "model": self.model,
                "stream": False,
                "prompt": (
                    f"Translate the following text from {src_lang} to {target}. "
                    f"Return only the translation, nothing else.\n\n{text}"
                ),
            }
        ).encode()
        request = urllib.request.Request(
            f"{self.base_url}/api/generate", data=payload,
            headers={"Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                body = json.loads(response.read())
        except (urllib.error.URLError, OSError) as exc:
            raise RuntimeError(
                f"Ollama not reachable at {self.base_url} "
                f"(engine.mt: ollama is a fallback only): {exc}"
            ) from exc
        return str(body.get("response", "")).strip()
