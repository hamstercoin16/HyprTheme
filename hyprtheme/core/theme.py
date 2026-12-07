"""Theme model.

A theme is a plain JSON-compatible dict with fixed sections. `DEFAULT_THEME`
is the schema: `normalize_theme()` merges any (partial, imported, old) theme
into it, coercing types and clamping ranges, so the rest of the code can
trust every key to exist and be valid.
"""

from __future__ import annotations

import copy
from typing import Any

from . import color

SCHEMA_VERSION = 1

COLOR_KEYS = (
    "background", "surface", "overlay", "text", "subtext",
    "accent", "accent2", "border_active", "border_inactive",
    "urgent", "warning", "success",
)

# Named bezier curves offered in the UI. Values are Hyprland/CSS cubic-bezier
# control points (x1, y1, x2, y2).
BEZIERS: dict[str, tuple[float, float, float, float]] = {
    "smooth": (0.25, 0.1, 0.25, 1.0),
    "snappy": (0.2, 0.9, 0.1, 1.0),
    "bounce": (0.05, 0.9, 0.1, 1.05),
    "overshoot": (0.34, 1.56, 0.64, 1.0),
    "easeOut": (0.0, 0.0, 0.2, 1.0),
    "linear": (0.0, 0.0, 1.0, 1.0),
}

WINDOW_STYLES = ("popin", "slide", "gnomed", "fade")
WORKSPACE_STYLES = ("slide", "slidevert", "fade", "slidefade", "slidefadevert")

DEFAULT_THEME: dict[str, Any] = {
    "schema": SCHEMA_VERSION,
    "name": "Untitled",
    "author": "",
    "dark": True,
    "colors": {
        "background": "#1e1e2e",
        "surface": "#313244",
        "overlay": "#45475a",
        "text": "#cdd6f4",
        "subtext": "#a6adc8",
        "accent": "#89b4fa",
        "accent2": "#cba6f7",
        "border_active": "#89b4fa",
        "border_inactive": "#45475a",
        "urgent": "#f38ba8",
        "warning": "#f9e2af",
        "success": "#a6e3a1",
    },
    # 16 ANSI colors for terminals; empty list = derive from colors.
    "terminal": [],
    "fonts": {
        "ui": "Noto Sans",
        "ui_size": 11,
        "ui_weight": 400,
        "mono": "JetBrainsMono Nerd Font",
        "mono_size": 12,
    },
    "appearance": {
        "rounding": 10,
        "border_size": 2,
        "gradient_border": False,
        "gaps_in": 5,
        "gaps_out": 15,
        "active_opacity": 1.0,
        "inactive_opacity": 0.92,
        "panel_opacity": 0.85,
        "terminal_opacity": 0.92,
        "blur_enabled": True,
        "blur_size": 6,
        "blur_passes": 2,
        "shadow_enabled": True,
        "shadow_range": 12,
        "shadow_opacity": 0.45,
        "dim_inactive": False,
    },
    "animations": {
        "enabled": True,
        "speed": 1.0,          # multiplier: 2.0 = twice as fast
        "bezier": "smooth",
        "window_in": "popin",
        "window_out": "popin",
        "workspace": "slide",
        "fade": True,
    },
    "wallpaper": {
        "path": "",
        "transition": "grow",
    },
    "gtk": {
        "theme": "",          # empty = leave the user's GTK theme alone
        "icon_theme": "",
        "cursor_theme": "",
        "cursor_size": 24,
    },
    "kvantum": {
        "theme": "",
    },
}

# (min, max) for numeric fields; anything outside is clamped.
RANGES: dict[str, tuple[float, float]] = {
    "fonts.ui_size": (6, 32),
    "fonts.ui_weight": (100, 900),
    "fonts.mono_size": (6, 32),
    "appearance.rounding": (0, 40),
    "appearance.border_size": (0, 10),
    "appearance.gaps_in": (0, 40),
    "appearance.gaps_out": (0, 80),
    "appearance.active_opacity": (0.1, 1.0),
    "appearance.inactive_opacity": (0.1, 1.0),
    "appearance.panel_opacity": (0.0, 1.0),
    "appearance.terminal_opacity": (0.1, 1.0),
    "appearance.blur_size": (1, 20),
    "appearance.blur_passes": (1, 6),
    "appearance.shadow_range": (0, 60),
    "appearance.shadow_opacity": (0.0, 1.0),
    "animations.speed": (0.25, 4.0),
    "gtk.cursor_size": (8, 96),
}

CHOICES: dict[str, tuple[str, ...]] = {
    "animations.bezier": tuple(BEZIERS),
    "animations.window_in": WINDOW_STYLES,
    "animations.window_out": WINDOW_STYLES,
    "animations.workspace": WORKSPACE_STYLES,
}


def _coerce(path: str, default: Any, value: Any) -> Any:
    """Return *value* converted to the type of *default*, or *default*."""
    try:
        if isinstance(default, bool):
            if isinstance(value, str):
                return value.strip().lower() in ("1", "true", "yes", "on")
            return bool(value)
        if isinstance(default, int):
            v: Any = int(round(float(value)))
        elif isinstance(default, float):
            v = float(value)
        elif isinstance(default, str):
            v = str(value)
            if path.startswith("colors."):
                return color.normalize(v)
            if path in CHOICES and v not in CHOICES[path]:
                return default
            return v
        elif isinstance(default, list):
            if path == "terminal":
                cols = [color.normalize(c) for c in value]
                return cols if len(cols) == 16 else []
            return list(value)
        else:
            return value
    except (TypeError, ValueError):
        return default
    if path in RANGES:
        lo, hi = RANGES[path]
        v = max(lo, min(hi, v))
        if isinstance(default, int):
            v = int(v)
    return v


def _merge(default: Any, value: Any, path: str = "") -> Any:
    if isinstance(default, dict):
        src = value if isinstance(value, dict) else {}
        return {
            k: _merge(dv, src[k], f"{path}.{k}" if path else k) if k in src else copy.deepcopy(dv)
            for k, dv in default.items()
        }
    return _coerce(path, default, value)


def normalize_theme(data: dict[str, Any] | None) -> dict[str, Any]:
    """Merge *data* into the schema. Unknown keys are dropped."""
    theme = _merge(DEFAULT_THEME, data or {})
    theme["schema"] = SCHEMA_VERSION
    if not theme["name"].strip():
        theme["name"] = "Untitled"
    return theme


def get(theme: dict[str, Any], path: str) -> Any:
    node: Any = theme
    for part in path.split("."):
        node = node[part]
    return node


def set_value(theme: dict[str, Any], path: str, value: Any) -> dict[str, Any]:
    """Return a copy of *theme* with *path* set (validated)."""
    new = copy.deepcopy(theme)
    parts = path.split(".")
    node = new
    for part in parts[:-1]:
        node = node[part]
    if parts[-1] not in node:
        raise KeyError(path)
    node[parts[-1]] = value
    return normalize_theme(new)


def terminal_colors(theme: dict[str, Any]) -> list[str]:
    return theme["terminal"] or color.terminal_palette(theme["colors"])
