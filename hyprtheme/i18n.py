"""Interface language: English (default) or Russian.

Strings are written in place as tr("English", "Русский"), so both versions
sit next to each other. The editor sets the language from its saved setting;
the command line stays English.
"""

from __future__ import annotations

LANGUAGES = ("en", "ru")
_lang = "en"


def lang() -> str:
    return _lang


def set_lang(code: str) -> str:
    global _lang
    _lang = code if code in LANGUAGES else "en"
    return _lang


def tr(en: str, ru: str) -> str:
    return ru if _lang == "ru" else en
