"""Engine: the only place that changes the system.

apply():   snapshot every file that will be touched -> run integrations ->
           remember the theme and the snapshot (for undo).
undo():    restore the snapshot taken before the last apply.
restore(): restore any snapshot by id.

UI and CLI talk to the engine only; they never touch config files.
"""

from __future__ import annotations

import json
import random
from pathlib import Path
from typing import Any, Iterable

from .. import paths
from ..i18n import LANGUAGES, tr
from ..integrations import Integration, all_integrations
from . import fonts, sharecode, wallpapers
from .snapshots import SnapshotManager
from .store import ThemeStore
from .theme import normalize_theme


class EngineError(Exception):
    pass


def _load_state() -> dict[str, Any]:
    try:
        data = json.loads(paths.state_file().read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, json.JSONDecodeError):
        return {}


def _save_state(state: dict[str, Any]) -> None:
    p = paths.state_file()
    tmp = p.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, indent=2, ensure_ascii=False), encoding="utf-8")
    tmp.replace(p)


class Engine:
    def __init__(self) -> None:
        self.store = ThemeStore()
        self.snapshots = SnapshotManager()
        self.integrations: list[Integration] = all_integrations()

    # ------------------------------------------------------------ state
    @property
    def state(self) -> dict[str, Any]:
        return _load_state()

    def current_theme(self) -> dict[str, Any] | None:
        t = self.state.get("theme")
        return normalize_theme(t) if t else None

    def current_theme_id(self) -> str:
        return self.state.get("theme_id", "")

    def enabled(self) -> dict[str, bool]:
        saved = self.state.get("enabled", {})
        return {i.name: bool(saved.get(i.name, True)) for i in self.integrations}

    def set_enabled(self, name: str, on: bool) -> None:
        if name not in {i.name for i in self.integrations}:
            raise EngineError(f"unknown integration {name}")
        st = self.state
        st.setdefault("enabled", {})[name] = bool(on)
        _save_state(st)

    def status(self) -> list[dict[str, Any]]:
        en = self.enabled()
        return [{"name": i.name, "title": i.title, "available": i.available(),
                 "enabled": en[i.name], "binary": i.binary,
                 "group": i.group} for i in self.integrations]

    # ------------------------------------------------------------ apply
    def _selected(self, only: Iterable[str] | None) -> list[Integration]:
        en = self.enabled()
        wanted = set(only) if only else None
        return [i for i in self.integrations
                if en[i.name] and (wanted is None or i.name in wanted)]

    def apply(self, theme: dict[str, Any], theme_id: str = "",
              only: Iterable[str] | None = None) -> dict[str, Any]:
        theme = normalize_theme(theme)
        targets = self._selected(only)
        active = [i for i in targets if i.available()]
        files: list[Path] = []
        for i in active:
            files += i.files(theme)
        st = self.state
        sid = self.snapshots.create(files, f"apply {theme['name']}", st.get("theme"))
        resolved = fonts.resolve_theme(theme)
        results = [i.apply(resolved) for i in targets]
        st["theme"] = theme
        st["theme_id"] = theme_id
        if theme["wallpaper"]["path"]:
            st["wallpaper"] = theme["wallpaper"]["path"]
        st.setdefault("undo", []).append(sid)
        st["undo"] = st["undo"][-50:]
        _save_state(st)
        return {"snapshot": sid, "results": [r.as_dict() for r in results]}

    def reapply(self) -> dict[str, str]:
        """Push the current theme into running apps again (login, after a
        crash) without writing any file or taking a snapshot."""
        theme = self.current_theme()
        if theme is None:
            raise EngineError("no theme applied yet")
        resolved = fonts.resolve_theme(theme)
        out = {}
        for i in self._selected(None):
            if not i.available():
                continue
            try:
                out[i.name] = i.reload(resolved) or "ok"
            except Exception as e:
                out[i.name] = f"failed: {e}"
        return out

    def live_preview(self, theme: dict[str, Any]) -> bool:
        """Push window-manager values to the running Hyprland without
        writing files. Revert with refresh_hyprland()."""
        for i in self.integrations:
            if i.name == "hyprland" and i.available() and self.enabled()["hyprland"]:
                return i.live_preview(normalize_theme(theme))  # type: ignore[attr-defined]
        return False

    def refresh_hyprland(self) -> None:
        for i in self.integrations:
            if i.name == "hyprland" and i.available():
                i.refresh(None)

    # ------------------------------------------------------------ wallpapers
    def _wallpaper_integration(self):
        for i in self.integrations:
            if i.name == "wallpaper":
                return i
        raise EngineError("wallpaper integration missing")

    def wallpaper_backend(self) -> str:
        return self._wallpaper_integration().backend()  # type: ignore[attr-defined]

    def wallpaper_animates(self) -> bool:
        """Whether GIF wallpapers play (awww/swww) or can't be set (hyprpaper)."""
        return self._wallpaper_integration().animates()  # type: ignore[attr-defined]

    def wallpaper_dirs(self) -> list[str]:
        saved = self.state.get("wallpaper_dirs")
        return list(saved) if isinstance(saved, list) else wallpapers.default_dirs()

    def set_wallpaper_dirs(self, dirs: list[str]) -> list[str]:
        clean: list[str] = []
        for d in dirs:
            d = str(Path(d).expanduser())
            if d and d not in clean:
                clean.append(d)
        st = self.state
        st["wallpaper_dirs"] = clean
        _save_state(st)
        return clean

    def add_wallpaper_dir(self, d: str) -> list[str]:
        if not Path(d).expanduser().is_dir():
            raise EngineError(tr(f"not a folder: {d}", f"это не папка: {d}"))
        return self.set_wallpaper_dirs(self.wallpaper_dirs() + [d])

    def ensure_wallpaper_dir(self, d: str) -> None:
        """Make sure images under *d* show up in the library."""
        target = Path(d).expanduser().resolve()
        for x in self.wallpaper_dirs():
            root = Path(x).expanduser().resolve()
            if target == root or root in target.parents:
                return
        self.add_wallpaper_dir(str(target))

    def pinterest_filters(self) -> list[str]:
        saved = self.state.get("pinterest_filters")
        known = {t[0] for t in wallpapers.PIN_TOPICS}
        return [k for k in saved if k in known] if isinstance(saved, list) else []

    def set_pinterest_filters(self, keys: list[str]) -> list[str]:
        known = [t[0] for t in wallpapers.PIN_TOPICS]
        clean = [k for k in known if k in keys]
        st = self.state
        st["pinterest_filters"] = clean
        _save_state(st)
        return clean

    def language(self) -> str:
        """Interface language of the editor: "en" (default) or "ru"."""
        code = self.state.get("language")
        return code if code in LANGUAGES else "en"

    def set_language(self, code: str) -> str:
        code = code if code in LANGUAGES else "en"
        st = self.state
        st["language"] = code
        _save_state(st)
        return code

    def remove_wallpaper_dir(self, d: str) -> list[str]:
        return self.set_wallpaper_dirs([x for x in self.wallpaper_dirs() if x != d])

    def list_wallpapers(self) -> list[dict[str, Any]]:
        return wallpapers.scan(self.wallpaper_dirs())

    def current_wallpaper(self) -> str:
        """What is on the desktop: asked from the daemon when it can tell,
        else the last image HyprTheme set."""
        cur = self._wallpaper_integration().query()  # type: ignore[attr-defined]
        if not cur:
            cur = self.state.get("wallpaper") or ""
        if not cur:
            t = self.current_theme()
            cur = t["wallpaper"]["path"] if t else ""
        return cur

    def set_wallpaper(self, path: str, transition: str | None = None) -> str:
        """Put *path* on the desktop now, without a snapshot or config write.

        The applied theme remembers it, so `reapply` (the login service)
        brings it back after a restart.
        """
        p = Path(path).expanduser()
        if not p.is_file():
            raise EngineError(tr(f"file not found: {path}", f"файл не найден: {path}"))
        if not wallpapers.is_image(p):
            raise EngineError(tr(f"not an image: {path}", f"это не картинка: {path}"))
        st = self.state
        theme = st.get("theme")
        if transition is None:
            transition = normalize_theme(theme)["wallpaper"]["transition"] if theme else "grow"
        try:
            how = self._wallpaper_integration().set_image(str(p), transition)  # type: ignore[attr-defined]
        except RuntimeError as e:
            raise EngineError(str(e)) from e
        st = self.state
        st["wallpaper"] = str(p)
        if st.get("theme"):
            st["theme"].setdefault("wallpaper", {})["path"] = str(p)
        _save_state(st)
        return how

    def random_wallpaper(self, transition: str | None = None) -> str:
        cur = self.current_wallpaper()
        gifs_ok = self.wallpaper_animates()
        pool = [w["path"] for w in self.list_wallpapers()
                if w["path"] != cur and (gifs_ok or not w["animated"])]
        if not pool:
            raise EngineError(tr("no wallpapers found: add a folder with images "
                                 "(hyprtheme wallpaper dirs add <folder>)",
                                 "обои не найдены: добавь папку с картинками"))
        pick = random.choice(pool)
        self.set_wallpaper(pick, transition)
        return pick

    # ------------------------------------------------------------ rollback
    def terminal_choices(self) -> list[dict[str, Any]]:
        from ..integrations import default_terminal
        return default_terminal.choices()

    def set_default_terminal(self, tid: str) -> dict[str, Any]:
        """Make *tid* the system terminal; the edited files are snapshotted
        first so the change shows up in history and can be restored."""
        from ..integrations import default_terminal
        st = self.state
        self.snapshots.create(default_terminal.files(), f"terminal → {tid}", st.get("theme"))
        try:
            return default_terminal.set_default(tid)
        except ValueError as e:
            raise EngineError(str(e)) from e

    def current_terminal_id(self) -> str:
        cur = [c for c in self.terminal_choices() if c["current"]]
        return str(cur[0]["id"]) if cur else ""

    # ------------------------------------------------------------ scheme codes
    def share_code(self, theme: dict[str, Any]) -> str:
        """Code for *theme* + default terminal + switched-off integrations."""
        disabled = [n for n, on in self.enabled().items() if not on]
        return sharecode.encode(theme, self.current_terminal_id(), disabled)

    def adopt_code_settings(self, decoded: dict[str, Any]) -> dict[str, Any]:
        """Take over the non-theme part of a decoded code: integration
        switches and the default terminal (only if it is installed here).
        Returns {"terminal": id or "", "terminal_missing": id or "", "toggled": [...]}."""
        out: dict[str, Any] = {"terminal": "", "terminal_missing": "", "toggled": []}
        names = {i.name for i in self.integrations}
        off = set(decoded["disabled"]) & names
        en = self.enabled()
        st = self.state
        for n in names:
            want = n not in off
            if en[n] != want:
                st.setdefault("enabled", {})[n] = want
                out["toggled"].append(n)
        if out["toggled"]:
            _save_state(st)
        tid = decoded["terminal"]
        if tid and tid != self.current_terminal_id():
            ids = {str(c["id"]) for c in self.terminal_choices() if c["installed"]}
            if tid in ids:
                self.set_default_terminal(tid)
                out["terminal"] = tid
            else:
                out["terminal_missing"] = tid
        return out

    def can_undo(self) -> bool:
        return bool(self.state.get("undo"))

    def undo(self) -> dict[str, Any]:
        st = self.state
        stack = st.get("undo", [])
        while stack:
            sid = stack.pop()
            st["undo"] = stack
            _save_state(st)
            try:
                return self.restore(sid, _from_undo=True)
            except Exception:
                continue  # snapshot was pruned or deleted: go further back
        raise EngineError(tr("nothing to undo", "нечего отменять"))

    def restore(self, sid: str, _from_undo: bool = False) -> dict[str, Any]:
        manifest = self.snapshots.restore(sid)
        theme = manifest.get("theme")
        st = self.state
        st["theme"] = theme
        st["theme_id"] = "" if theme is None else st.get("theme_id", "")
        if not _from_undo:
            st["undo"] = []  # history jumped: the old undo chain no longer applies
        _save_state(st)
        touched = {str(Path(e["path"]).parent) for e in manifest["files"]}
        resolved = fonts.resolve_theme(normalize_theme(theme)) if theme else None
        probe = resolved or normalize_theme(None)
        live = {}
        for i in self.integrations:
            if i.available() and (any(str(f.parent) in touched for f in i.files(probe))
                                  or i.name in ("gtk", "wallpaper")):
                live[i.name] = i.refresh(resolved)
        return {"snapshot": sid, "theme": theme, "live": live}

    def delete_snapshot(self, sid: str) -> None:
        """Delete one snapshot. The original-configs one is never deleted."""
        self.delete_snapshots([sid])

    def delete_snapshots(self, sids: Iterable[str]) -> int:
        """Delete several snapshots. All ids are checked first, so either
        all of them go or none. Returns how many were deleted."""
        sids = list(dict.fromkeys(sids))
        for sid in sids:
            if self.snapshots.get(sid).get("pinned"):
                raise EngineError(tr("the original-configs snapshot cannot be deleted",
                                     "снимок исходных конфигов удалить нельзя"))
        for sid in sids:
            self.snapshots.delete(sid)
        st = self.state
        st["undo"] = [x for x in st.get("undo", []) if x not in sids]
        _save_state(st)
        return len(sids)

    def clear_snapshots(self) -> int:
        """Delete every snapshot except the original configs. Returns how many."""
        gone = [s["id"] for s in self.snapshots.list() if not s["pinned"]]
        for sid in gone:
            self.snapshots.delete(sid)
        st = self.state
        st["undo"] = []
        _save_state(st)
        return len(gone)

    def restore_original(self) -> dict[str, Any]:
        pinned = [s for s in self.snapshots.list() if s["pinned"]]
        if not pinned:
            raise EngineError(tr("HyprTheme has not changed anything yet", "HyprTheme ещё ничего не менял"))
        return self.restore(pinned[0]["id"])
