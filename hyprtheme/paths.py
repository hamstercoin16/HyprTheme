"""Filesystem locations. Everything lives under the user's home: no root needed.

All paths are computed on call (not at import) so tests can point HOME /
XDG_* at a temporary directory.
"""

from __future__ import annotations

import os
from pathlib import Path


def home() -> Path:
    return Path(os.environ.get("HOME", str(Path.home())))


def config_home() -> Path:
    return Path(os.environ.get("XDG_CONFIG_HOME") or home() / ".config")


def data_home() -> Path:
    return Path(os.environ.get("XDG_DATA_HOME") or home() / ".local" / "share")


def app_data() -> Path:
    """~/.local/share/hyprtheme — themes, snapshots, state."""
    p = data_home() / "hyprtheme"
    p.mkdir(parents=True, exist_ok=True)
    return p


def user_themes_dir() -> Path:
    p = app_data() / "themes"
    p.mkdir(parents=True, exist_ok=True)
    return p


def snapshots_dir() -> Path:
    p = app_data() / "snapshots"
    p.mkdir(parents=True, exist_ok=True)
    return p


def state_file() -> Path:
    return app_data() / "state.json"


def builtin_presets_dir() -> Path:
    return Path(__file__).resolve().parent / "presets"
