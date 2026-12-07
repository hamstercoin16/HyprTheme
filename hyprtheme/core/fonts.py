"""Installed-font lookup via fontconfig, with fallbacks for missing fonts.

Presets name popular fonts (Inter, JetBrainsMono Nerd Font) that may not be
installed. Before writing configs the engine swaps a missing family for the
closest installed one, so apps never end up with a broken font setting.
"""

from __future__ import annotations

import copy
import shutil
import subprocess
from functools import lru_cache
from typing import Any

UI_FALLBACKS = ("Inter", "Noto Sans", "Cantarell", "Roboto", "Ubuntu", "DejaVu Sans", "sans-serif")
MONO_FALLBACKS = ("JetBrainsMono Nerd Font", "JetBrains Mono", "FiraCode Nerd Font", "Fira Code",
                  "Hack", "Noto Sans Mono", "DejaVu Sans Mono", "monospace")


@lru_cache(maxsize=1)
def installed() -> frozenset[str]:
    """All installed family names (empty set if fontconfig is unavailable)."""
    if not shutil.which("fc-list"):
        return frozenset()
    try:
        out = subprocess.run(["fc-list", ":", "family"], capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.TimeoutExpired):
        return frozenset()
    names = set()
    for line in out.splitlines():
        for part in line.split(","):
            if part.strip():
                names.add(part.strip())
    return frozenset(names)


def is_installed(family: str) -> bool:
    fams = installed()
    return not fams or family in fams or family in ("sans-serif", "monospace", "serif")


def resolve(family: str, fallbacks: tuple[str, ...]) -> str:
    if is_installed(family):
        return family
    for f in fallbacks:
        if is_installed(f):
            return f
    return fallbacks[-1]


def resolve_theme(theme: dict[str, Any]) -> dict[str, Any]:
    t = copy.deepcopy(theme)
    t["fonts"]["ui"] = resolve(t["fonts"]["ui"], UI_FALLBACKS)
    t["fonts"]["mono"] = resolve(t["fonts"]["mono"], MONO_FALLBACKS)
    return t
