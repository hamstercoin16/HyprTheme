"""Wallpaper library: which folders to look in and the images found there.

Nothing here changes the desktop; Engine.set_wallpaper() does that.
"""

from __future__ import annotations

import os
import re
import urllib.request
from pathlib import Path
from typing import Any

from .. import paths
from ..i18n import tr

IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif"}
# Played as animation by awww / swww; hyprpaper can't show them.
ANIMATED_EXT = {".gif"}
MAX_DEPTH = 4
MAX_IMAGES = 5000
# Subfolders that are almost never wallpapers. Added as a root, they still scan.
SKIP_DIRS = {"screenshots", "скриншоты", "снимки экрана", "screencasts"}


def pictures_dir() -> Path:
    """XDG Pictures folder (~/Pictures, ~/Изображения, …)."""
    cfg = paths.config_home() / "user-dirs.dirs"
    try:
        for line in cfg.read_text(encoding="utf-8").splitlines():
            if line.startswith("XDG_PICTURES_DIR="):
                v = line.split("=", 1)[1].strip().strip('"')
                return Path(v.replace("$HOME", str(paths.home())))
    except OSError:
        pass
    return paths.home() / "Pictures"


def default_dirs() -> list[str]:
    cands = [paths.home() / "Wallpapers", paths.home() / "wallpapers", pictures_dir()]
    seen, out = set(), []
    for c in cands:
        if c.is_dir() and c.resolve() not in seen:
            seen.add(c.resolve())
            out.append(str(c))
    return out


def is_image(p: Path) -> bool:
    return p.suffix.lower() in IMAGE_EXT


def is_animated(p: Path | str) -> bool:
    return Path(p).suffix.lower() in ANIMATED_EXT


def scan(dirs: list[str]) -> list[dict[str, Any]]:
    """Images under *dirs* (recursive, hidden folders skipped), newest first.

    Each entry: path, name, folder (relative to its root, "" for the root
    itself), root, mtime, animated (a GIF).
    """
    found: dict[str, dict[str, Any]] = {}
    for root in dirs:
        base = Path(root).expanduser()
        if not base.is_dir():
            continue
        for cur, subdirs, files in os.walk(base, followlinks=False):
            rel = Path(cur).relative_to(base)
            depth = len(rel.parts)
            subdirs[:] = ([d for d in subdirs if not d.startswith(".") and d.lower() not in SKIP_DIRS]
                          if depth < MAX_DEPTH else [])
            for f in files:
                p = Path(cur) / f
                if f.startswith(".") or not is_image(p):
                    continue
                key = str(p.resolve())
                if key in found:
                    continue
                try:
                    mtime = p.stat().st_mtime
                except OSError:
                    continue
                found[key] = {"path": str(p), "name": p.name,
                              "folder": "" if depth == 0 else str(rel),
                              "root": str(base), "mtime": mtime,
                              "animated": is_animated(p)}
                if len(found) >= MAX_IMAGES:
                    break
    return sorted(found.values(), key=lambda e: e["mtime"], reverse=True)


# ------------------------------------------------------------ Pinterest
PIN_HOST = re.compile(r"^https://([a-z0-9-]+\.)*pinimg\.com/")
# i.pinimg.com/236x/ab/cd/ef/hash.jpg -> i.pinimg.com/originals/ab/cd/ef/hash.jpg
PIN_SIZE = re.compile(r"(pinimg\.com)/(?:\d+x\d*|\d+x)/")
MAX_DOWNLOAD = 64 * 1024 * 1024


def pinterest_dir() -> Path:
    return pictures_dir() / "Pinterest"


def pinterest_candidates(url: str) -> list[str]:
    """Image URLs to try, best first: the original upload, then *url* itself.

    A GIF pin shows a still .jpg thumbnail while its original is a .gif, so
    when the original under the thumbnail's name is missing, the .gif is next.
    """
    full = PIN_SIZE.sub(r"\1/originals/", url, count=1)
    if full == url:
        return [url]
    base, dot, ext = full.rpartition(".")
    gif = f"{base}.gif" if dot and "/" not in ext and ext.lower() != "gif" else ""
    return [c for c in (full, gif, url) if c]


def _ext_for(content_type: str, url: str) -> str:
    ct = content_type.split(";")[0].strip().lower()
    by_type = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp",
               "image/gif": ".gif", "image/avif": ".avif", "image/bmp": ".bmp"}
    if ct in by_type:
        return by_type[ct]
    suffix = Path(url.split("?")[0]).suffix.lower()
    return suffix if suffix in IMAGE_EXT else ".jpg"


def download_pinterest(url: str, dest: Path | None = None) -> Path:
    """Save a Pinterest image (largest size available) into *dest* and return
    its path. Already downloaded images are not fetched again."""
    if not PIN_HOST.match(url):
        raise ValueError(tr("not a Pinterest image (expected a pinimg.com address)",
                            "это не картинка Pinterest (ожидался адрес pinimg.com)"))
    dest = dest or pinterest_dir()
    dest.mkdir(parents=True, exist_ok=True)
    stem = Path(url.split("?")[0]).stem or "pin"
    for old in dest.glob(stem + ".*"):
        if is_image(old):
            return old
    last: Exception | None = None
    for cand in pinterest_candidates(url):
        req = urllib.request.Request(cand, headers={
            "User-Agent": "Mozilla/5.0 (X11; Linux x86_64)",
            "Referer": "https://www.pinterest.com/"})
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                ctype = r.headers.get("Content-Type", "")
                if not ctype.startswith("image/"):
                    raise ValueError(tr(f"the server sent something other than an image ({ctype or 'no type'})",
                                        f"сервер вернул не картинку ({ctype or 'без типа'})"))
                data = r.read(MAX_DOWNLOAD + 1)
                if len(data) > MAX_DOWNLOAD:
                    raise ValueError(tr("the image is too large", "картинка слишком большая"))
        except Exception as e:  # try the next size
            last = e
            continue
        out = dest / (stem + _ext_for(ctype, cand))
        tmp = out.with_suffix(out.suffix + ".part")
        tmp.write_bytes(data)
        tmp.replace(out)
        return out
    raise ValueError(tr(f"download failed: {last}", f"не удалось скачать: {last}"))


# ------------------------------------------------------------ Pinterest search
# Topics offered as filters: key, English label, Russian label, search words.
PIN_TOPICS: list[tuple[str, str, str, str]] = [
    ("anime", "Anime", "Аниме", "anime"),
    ("games", "Games", "Игры", "video game"),
    ("nature", "Nature", "Природа", "nature landscape"),
    ("space", "Space", "Космос", "space galaxy"),
    ("city", "City", "Город", "city night"),
    ("minimal", "Minimalism", "Минимализм", "minimalist"),
    ("abstract", "Abstract", "Абстракция", "abstract"),
    ("cyberpunk", "Cyberpunk", "Киберпанк", "cyberpunk"),
    ("synthwave", "Synthwave", "Синтвейв", "synthwave retro"),
    ("lofi", "Lo-fi", "Lo-fi", "lofi aesthetic"),
    ("pixel", "Pixel art", "Пиксель-арт", "pixel art"),
    ("fantasy", "Fantasy", "Фэнтези", "fantasy art"),
    ("cars", "Cars", "Машины", "cars jdm"),
]
_TOPIC_WORDS = {k: words for k, _, _, words in PIN_TOPICS}


def color_word(hex_color: str) -> tuple[str, str]:
    """Plain colour name of *hex_color* for a search: (english, russian)."""
    from .color import to_hsl
    h, s, l = to_hsl(hex_color)
    if l < 12:
        return "black", "чёрный"
    if l > 92:
        return "white", "белый"
    if s < 18:
        return ("dark grey", "тёмно-серый") if l < 40 else ("grey", "серый")
    if h < 12 or h >= 345:
        name = ("pink", "розовый") if l > 72 else ("red", "красный")
    elif h < 40:
        name = ("beige", "бежевый") if l > 75 else ("orange", "оранжевый")
    elif h < 68:
        name = ("yellow", "жёлтый")
    elif h < 165:
        name = ("green", "зелёный")
    elif h < 200:
        name = ("teal", "бирюзовый")
    elif h < 255:
        name = ("blue", "синий")
    elif h < 290:
        name = ("purple", "фиолетовый")
    else:
        name = ("pink", "розовый")
    if l > 75 and name[0] not in ("pink", "beige"):
        return "pastel " + name[0], "пастельный " + name[1]
    return name


def pinterest_query(accent: str, topic: str = "") -> str:
    """Search text: the theme colour plus one topic (a PIN_TOPICS key or
    the user's own words)."""
    words = _TOPIC_WORDS.get(topic, topic.strip()) or "aesthetic"
    return f"{color_word(accent)[0]} {words} desktop wallpaper"


def pinterest_search_url(query: str) -> str:
    from urllib.parse import quote_plus
    return "https://www.pinterest.com/search/pins/?q=" + quote_plus(query)
