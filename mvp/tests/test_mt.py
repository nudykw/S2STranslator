"""MT: Argos direct/pivot/identity, missing pair, Ollama unreachable."""

from __future__ import annotations

import pytest

from s2st.mt import ArgosTranslator, OllamaTranslator

pytest.importorskip("argostranslate")


def test_identity_translation_needs_no_packages():
    assert ArgosTranslator().translate("Привіт", "uk", "uk") == "Привіт"


def test_en_to_ru_and_en_to_uk():
    translator = ArgosTranslator()
    assert "привет" in translator.translate("Hello, how are you?", "en", "ru").lower()
    assert "привіт" in translator.translate("Hello, how are you?", "en", "uk").lower()


def test_de_via_english_pivot():
    assert "привет" in ArgosTranslator().translate("Hallo, wie geht es dir?", "de", "ru").lower()


def test_missing_pair_is_clear_error():
    with pytest.raises(RuntimeError, match="not installed"):
        ArgosTranslator().translate("Bonjour", "fr", "ru")


def test_ollama_unreachable_is_clear_error():
    with pytest.raises(RuntimeError, match="Ollama not reachable"):
        OllamaTranslator(base_url="http://127.0.0.1:9").translate("Hello", "en", "ru")
