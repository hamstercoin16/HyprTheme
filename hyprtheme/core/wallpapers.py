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

IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".avif"}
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


def scan(dirs: list[str]) -> list[dict[str, Any]]:
    """Images under *dirs* (recursive, hidden folders skipped), newest first.

    Each entry: path, name, folder (relative to its root, "" for the root
    itself), root, mtime.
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
                              "root": str(base), "mtime": mtime}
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
    """Image URLs to try, best first: the original upload, then *url* itself."""
    full = PIN_SIZE.sub(r"\1/originals/", url, count=1)
    return [full, url] if full != url else [url]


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
        raise ValueError("это не картинка Pinterest (ожидался адрес pinimg.com)")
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
                    raise ValueError(f"сервер вернул не картинку ({ctype or 'без типа'})")
                data = r.read(MAX_DOWNLOAD + 1)
                if len(data) > MAX_DOWNLOAD:
                    raise ValueError("картинка слишком большая")
        except Exception as e:  # try the next size
            last = e
            continue
        out = dest / (stem + _ext_for(ctype, cand))
        tmp = out.with_suffix(out.suffix + ".part")
        tmp.write_bytes(data)
        tmp.replace(out)
        return out
    raise ValueError(f"не удалось скачать: {last}")
