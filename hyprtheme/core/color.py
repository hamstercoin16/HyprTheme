"""Color helpers: parsing, HEX/RGB/HSL conversion and harmony generation.

Colors are stored everywhere as "#rrggbb" (lowercase). Alpha, when an app
needs it, is added by the integration that writes the config.
"""

from __future__ import annotations

import colorsys
import re

_HEX_RE = re.compile(r"^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")


def normalize(value: str) -> str:
    """Return "#rrggbb" for "#rgb", "rrggbb", "#rrggbbaa" (alpha dropped)."""
    m = _HEX_RE.match(value.strip())
    if not m:
        raise ValueError(f"not a hex color: {value!r}")
    h = m.group(1)
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return "#" + h[:6].lower()


def is_color(value: object) -> bool:
    return isinstance(value, str) and bool(_HEX_RE.match(value.strip()))


def to_rgb(hex_color: str) -> tuple[int, int, int]:
    h = normalize(hex_color)[1:]
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def from_rgb(r: float, g: float, b: float) -> str:
    def c(v: float) -> int:
        return max(0, min(255, round(v)))

    return "#{:02x}{:02x}{:02x}".format(c(r), c(g), c(b))


def to_hsl(hex_color: str) -> tuple[float, float, float]:
    """Hue 0-360, saturation 0-100, lightness 0-100."""
    r, g, b = (v / 255 for v in to_rgb(hex_color))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return h * 360, s * 100, l * 100


def from_hsl(h: float, s: float, l: float) -> str:
    r, g, b = colorsys.hls_to_rgb((h % 360) / 360, max(0, min(l, 100)) / 100, max(0, min(s, 100)) / 100)
    return from_rgb(r * 255, g * 255, b * 255)


def mix(a: str, b: str, t: float) -> str:
    """Linear mix: t=0 -> a, t=1 -> b."""
    ra, ga, ba = to_rgb(a)
    rb, gb, bb = to_rgb(b)
    return from_rgb(ra + (rb - ra) * t, ga + (gb - ga) * t, ba + (bb - ba) * t)


def lighten(c: str, amount: float) -> str:
    h, s, l = to_hsl(c)
    return from_hsl(h, s, l + amount)


def luminance(c: str) -> float:
    def ch(v: int) -> float:
        v = v / 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4

    r, g, b = to_rgb(c)
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def contrast(a: str, b: str) -> float:
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def rgba_hypr(c: str, alpha: float = 1.0) -> str:
    """Hyprland color literal: rgba(rrggbbaa)."""
    a = max(0, min(255, round(alpha * 255)))
    return f"rgba({normalize(c)[1:]}{a:02x})"


def rgba_css(c: str, alpha: float = 1.0) -> str:
    r, g, b = to_rgb(c)
    return f"rgba({r}, {g}, {b}, {alpha:.2f})"


HARMONIES = ("complementary", "analogous", "triadic", "split", "tetradic", "monochrome")


def harmony(base: str, mode: str) -> list[str]:
    """Return a list of colors harmonizing with *base* (base first)."""
    h, s, l = to_hsl(base)
    if mode == "complementary":
        offsets = [0, 180]
    elif mode == "analogous":
        offsets = [0, -30, 30, -60, 60]
    elif mode == "triadic":
        offsets = [0, 120, 240]
    elif mode == "split":
        offsets = [0, 150, 210]
    elif mode == "tetradic":
        offsets = [0, 90, 180, 270]
    elif mode == "monochrome":
        return [from_hsl(h, s, max(8, min(92, l + d))) for d in (0, -30, -15, 15, 30)]
    else:
        raise ValueError(f"unknown harmony: {mode}")
    return [from_hsl(h + o, s, l) for o in offsets]


def scheme_from_accent(accent: str, mode: str = "analogous", dark: bool = True) -> dict[str, str]:
    """Build a full UI color set (background, text, accents...) from one accent."""
    h, s, _ = to_hsl(accent)
    colors = harmony(accent, mode)
    second = colors[1] if len(colors) > 1 else lighten(accent, 15)
    tint_s = min(s, 30)
    if dark:
        bg, surface, overlay = from_hsl(h, tint_s, 8), from_hsl(h, tint_s, 12), from_hsl(h, tint_s, 18)
        text, subtext = from_hsl(h, 20, 92), from_hsl(h, 15, 70)
    else:
        bg, surface, overlay = from_hsl(h, tint_s, 97), from_hsl(h, tint_s, 92), from_hsl(h, tint_s, 85)
        text, subtext = from_hsl(h, 25, 12), from_hsl(h, 15, 35)
    return {
        "background": bg,
        "surface": surface,
        "overlay": overlay,
        "text": text,
        "subtext": subtext,
        "accent": normalize(accent),
        "accent2": second,
        "border_active": normalize(accent),
        "border_inactive": overlay,
        "urgent": from_hsl(355, 75, 62),
        "warning": from_hsl(38, 90, 62),
        "success": from_hsl(140, 50, 58),
    }


def terminal_palette(colors: dict[str, str]) -> list[str]:
    """Derive a 16-color ANSI palette that fits the scheme."""
    bg, fg, acc = colors["background"], colors["text"], colors["accent"]
    _, s, _ = to_hsl(acc)
    s = max(45, min(s, 80))
    hues = {"red": 355, "green": 135, "yellow": 42, "blue": 215, "magenta": 300, "cyan": 185}
    normal = [from_hsl(hh, s, 62) for hh in hues.values()]
    bright = [from_hsl(hh, s, 72) for hh in hues.values()]
    return [mix(bg, fg, 0.18), *normal, mix(bg, fg, 0.8), mix(bg, fg, 0.35), *bright, fg]
