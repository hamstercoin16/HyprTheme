"""Wallpaper library: which folders to look in and the images found there.

Nothing here changes the desktop; Engine.set_wallpaper() does that.
"""

from __future__ import annotations

import os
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
