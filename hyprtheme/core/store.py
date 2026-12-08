"""Theme storage: built-in presets (read-only) and user themes (JSON files).

Theme ids: built-ins are "builtin:<file stem>", user themes "user:<file stem>".
"""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any

from .. import paths
from ..i18n import tr
from .theme import normalize_theme


class StoreError(Exception):
    pass


def _slug(name: str) -> str:
    s = re.sub(r"[^\w\-]+", "-", name.strip().lower(), flags=re.UNICODE).strip("-")
    return s or "theme"


def _read(path: Path) -> dict[str, Any]:
    try:
        return normalize_theme(json.loads(path.read_text(encoding="utf-8")))
    except (OSError, json.JSONDecodeError) as e:
        raise StoreError(f"cannot read theme {path}: {e}") from e


def _write_atomic(path: Path, data: dict[str, Any]) -> None:
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    tmp.replace(path)


class ThemeStore:
    def list(self) -> list[dict[str, Any]]:
        """All themes as {id, name, builtin, colors} summaries, built-ins first."""
        out = []
        for kind, folder in (("builtin", paths.builtin_presets_dir()), ("user", paths.user_themes_dir())):
            for f in sorted(folder.glob("*.json")):
                try:
                    t = _read(f)
                except StoreError:
                    continue
                out.append({"id": f"{kind}:{f.stem}", "name": t["name"], "builtin": kind == "builtin",
                            "colors": t["colors"], "dark": t["dark"]})
        if out:
            builtins = [t for t in out if t["builtin"]]
            users = sorted((t for t in out if not t["builtin"]), key=lambda t: t["name"].lower())
            out = builtins + users
        return out

    def _path(self, theme_id: str) -> Path:
        kind, _, stem = theme_id.partition(":")
        if kind == "builtin":
            folder = paths.builtin_presets_dir()
        elif kind == "user":
            folder = paths.user_themes_dir()
        else:
            raise StoreError(f"bad theme id: {theme_id}")
        if not stem or "/" in stem or stem.startswith("."):
            raise StoreError(f"bad theme id: {theme_id}")
        return folder / f"{stem}.json"

    def load(self, theme_id: str) -> dict[str, Any]:
        p = self._path(theme_id)
        if not p.exists():
            raise StoreError(f"theme not found: {theme_id}")
        return _read(p)

    def find(self, name_or_id: str) -> str:
        """Resolve a user-typed name (case-insensitive) or id to an id."""
        themes = self.list()
        for t in themes:
            if t["id"] == name_or_id:
                return t["id"]
        key = name_or_id.strip().lower()
        for t in themes:
            if t["name"].lower() == key or t["id"].split(":", 1)[1] == _slug(key):
                return t["id"]
        raise StoreError(f"no theme called {name_or_id!r}")

    def next_auto_name(self) -> str:
        """"Theme 1", "Theme 2", ... ("Тема N" in Russian): first unused number."""
        used = {t["name"] for t in self.list()}
        word = tr("Theme", "Тема")
        n = 1
        while f"{word} {n}" in used:
            n += 1
        return f"{word} {n}"

    def save(self, theme: dict[str, Any], name: str | None = None, theme_id: str | None = None) -> str:
        """Save as a user theme. Overwrites *theme_id* if it's a user theme,
        otherwise creates a new file. Returns the id."""
        theme = normalize_theme(theme)
        if name is not None and name.strip():
            theme["name"] = name.strip()
        elif not theme_id or not theme_id.startswith("user:"):
            theme["name"] = self.next_auto_name()
        if theme_id and theme_id.startswith("user:"):
            path = self._path(theme_id)
        else:
            base = _slug(theme["name"])
            path = paths.user_themes_dir() / f"{base}.json"
            i = 2
            while path.exists():
                path = paths.user_themes_dir() / f"{base}-{i}.json"
                i += 1
        _write_atomic(path, theme)
        return f"user:{path.stem}"

    def duplicate(self, theme_id: str) -> str:
        t = self.load(theme_id)
        names = {x["name"] for x in self.list()}
        copy = tr("copy", "копия")
        name = f"{t['name']} ({copy})"
        i = 2
        while name in names:
            name = f"{t['name']} ({copy} {i})"
            i += 1
        return self.save(t, name=name)

    def rename(self, theme_id: str, new_name: str) -> str:
        if not theme_id.startswith("user:"):
            raise StoreError(tr("built-in presets can't be renamed; duplicate them first",
                                "готовые пресеты нельзя переименовать — сначала продублируй"))
        t = self.load(theme_id)
        t["name"] = new_name.strip() or t["name"]
        _write_atomic(self._path(theme_id), t)
        return theme_id

    def delete(self, theme_id: str) -> None:
        if not theme_id.startswith("user:"):
            raise StoreError(tr("built-in presets can't be deleted", "готовые пресеты нельзя удалить"))
        self._path(theme_id).unlink(missing_ok=True)

    def export(self, theme_id: str, dest: str | Path) -> Path:
        dest = Path(dest).expanduser()
        if dest.is_dir():
            dest = dest / f"{_slug(self.load(theme_id)['name'])}.hyprtheme.json"
        _write_atomic(dest, self.load(theme_id))
        return dest

    def import_file(self, src: str | Path) -> str:
        src = Path(src).expanduser()
        try:
            raw = json.loads(src.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as e:
            raise StoreError(tr(f"cannot import {src}: {e}", f"не удалось импортировать {src}: {e}")) from e
        if not isinstance(raw, dict) or "colors" not in raw:
            raise StoreError(tr(f"{src} is not a HyprTheme theme", f"{src} — это не тема HyprTheme"))
        theme = normalize_theme(raw)
        existing = {t["name"] for t in self.list()}
        name = theme["name"]
        if name in existing:
            name = f"{name} ({tr('import', 'импорт')})"
        return self.save(theme, name=name)
