"""Scheme codes: a whole setup as one short text you can copy and paste.

    HT1-7xQ2m-Bf9kL-...

A code holds the full theme (colours, 16 ANSI colours, fonts, appearance,
animations, wallpaper, GTK/Kvantum names), the chosen default terminal and
which integrations are switched off. The same settings always give the same
code, so it works as the scheme's id.

Layout: "HT" + format version, then base58 of
    raw-deflate(compact JSON) + 2 bytes of CRC32 (catches typos),
split into groups of five. Inside the JSON every setting is addressed by its
index in FIELDS and only values that differ from DEFAULT_THEME are stored.
FIELDS is frozen: new settings are appended at the end, never reordered, so
old codes keep decoding.
"""

from __future__ import annotations

import json
import zlib
from typing import Any

from .theme import DEFAULT_THEME, normalize_theme

VERSION = 1
PREFIX = f"HT{VERSION}"
GROUP = 5

ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
_INDEX = {c: i for i, c in enumerate(ALPHABET)}

# Index -> theme path. Append only.
FIELDS: tuple[str, ...] = (
    "name", "author", "dark",
    "colors.background", "colors.surface", "colors.overlay", "colors.text",
    "colors.subtext", "colors.accent", "colors.accent2", "colors.border_active",
    "colors.border_inactive", "colors.urgent", "colors.warning", "colors.success",
    "terminal",
    "fonts.ui", "fonts.ui_size", "fonts.ui_weight", "fonts.mono", "fonts.mono_size",
    "appearance.rounding", "appearance.border_size", "appearance.gradient_border",
    "appearance.gaps_in", "appearance.gaps_out", "appearance.active_opacity",
    "appearance.inactive_opacity", "appearance.panel_opacity",
    "appearance.terminal_opacity", "appearance.blur_enabled", "appearance.blur_size",
    "appearance.blur_passes", "appearance.shadow_enabled", "appearance.shadow_range",
    "appearance.shadow_opacity", "appearance.dim_inactive",
    "animations.enabled", "animations.speed", "animations.bezier",
    "animations.window_in", "animations.window_out", "animations.workspace",
    "animations.fade",
    "wallpaper.path", "wallpaper.transition",
    "gtk.theme", "gtk.icon_theme", "gtk.cursor_theme", "gtk.cursor_size",
    "kvantum.theme",
)


class CodeError(ValueError):
    pass


def _get(d: dict[str, Any], path: str) -> Any:
    for p in path.split("."):
        d = d[p]
    return d


def _put(d: dict[str, Any], path: str, value: Any) -> None:
    *head, last = path.split(".")
    for p in head:
        d = d.setdefault(p, {})
    d[last] = value


def _pack_value(path: str, v: Any) -> Any:
    # "#1e1e2e" -> "1e1e2e": colours are most of the payload.
    if path.startswith("colors."):
        return v.lstrip("#")
    if path == "terminal":
        return "".join(c.lstrip("#") for c in v)
    if isinstance(v, float):
        return round(v, 3)
    return v


def _unpack_value(path: str, v: Any) -> Any:
    if path.startswith("colors.") and isinstance(v, str):
        return "#" + v
    if path == "terminal" and isinstance(v, str):
        return ["#" + v[i:i + 6] for i in range(0, len(v), 6)]
    return v


def _b58encode(data: bytes) -> str:
    n = int.from_bytes(data, "big")
    out = []
    while n:
        n, r = divmod(n, 58)
        out.append(ALPHABET[r])
    pad = len(data) - len(data.lstrip(b"\0"))
    return ALPHABET[0] * pad + "".join(reversed(out))


def _b58decode(text: str) -> bytes:
    n = 0
    for c in text:
        if c not in _INDEX:
            raise CodeError(f"bad character {c!r}")
        n = n * 58 + _INDEX[c]
    pad = len(text) - len(text.lstrip(ALPHABET[0]))
    body = n.to_bytes((n.bit_length() + 7) // 8, "big") if n else b""
    return b"\0" * pad + body


def encode(theme: dict[str, Any], terminal: str = "", disabled: list[str] | tuple[str, ...] = ()) -> str:
    """Code for *theme* plus the default terminal id and switched-off integrations."""
    theme = normalize_theme(theme)
    payload: dict[str, Any] = {}
    for i, path in enumerate(FIELDS):
        v = _get(theme, path)
        if v != _get(DEFAULT_THEME, path):
            payload[str(i)] = _pack_value(path, v)
    if terminal:
        payload["t"] = terminal
    if disabled:
        payload["x"] = sorted(set(disabled))
    raw = json.dumps(payload, separators=(",", ":"), sort_keys=True, ensure_ascii=False).encode()
    comp = zlib.compressobj(9, zlib.DEFLATED, -15)
    body = comp.compress(raw) + comp.flush()
    crc = (zlib.crc32(body) & 0xFFFF).to_bytes(2, "big")
    # Leading 0x01 keeps leading zero bytes of the body from being lost.
    text = _b58encode(b"\x01" + body + crc)
    return "-".join([PREFIX] + [text[i:i + GROUP] for i in range(0, len(text), GROUP)])


def decode(code: str) -> dict[str, Any]:
    """Returns {"theme": normalized theme, "terminal": str, "disabled": [str]}.
    Raises CodeError for anything that isn't a valid code."""
    s = "".join(code.split())  # tolerate line breaks and spaces from chats
    head, _, rest = s.partition("-")
    if not head.upper().startswith("HT") or not rest:
        raise CodeError("not a HyprTheme code")
    if head[2:] != str(VERSION):
        raise CodeError(f"unsupported code version {head[2:]!r}")
    data = _b58decode(rest.replace("-", ""))
    if len(data) < 4 or data[0] != 1:
        raise CodeError("code is damaged")
    body, crc = data[1:-2], data[-2:]
    if (zlib.crc32(body) & 0xFFFF).to_bytes(2, "big") != crc:
        raise CodeError("code is damaged (checksum mismatch)")
    try:
        payload = json.loads(zlib.decompress(body, -15))
    except (zlib.error, ValueError) as e:
        raise CodeError("code is damaged") from e
    if not isinstance(payload, dict):
        raise CodeError("code is damaged")
    theme: dict[str, Any] = {}
    for key, v in payload.items():
        if key.isdigit() and int(key) < len(FIELDS):
            path = FIELDS[int(key)]
            _put(theme, path, _unpack_value(path, v))
    terminal = payload.get("t", "")
    disabled = payload.get("x", [])
    return {
        "theme": normalize_theme(theme),
        "terminal": terminal if isinstance(terminal, str) else "",
        "disabled": [x for x in disabled if isinstance(x, str)] if isinstance(disabled, list) else [],
    }
