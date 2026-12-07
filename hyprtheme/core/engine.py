"""Engine: the only place that changes the system.

apply():   snapshot every file that will be touched -> run integrations ->
           remember the theme and the snapshot (for undo).
undo():    restore the snapshot taken before the last apply.
restore(): restore any snapshot by id.

UI and CLI talk to the engine only; they never touch config files.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Iterable

from .. import paths
from ..integrations import Integration, all_integrations
from . import fonts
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
                 "enabled": en[i.name], "binary": i.binary} for i in self.integrations]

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

    # ------------------------------------------------------------ rollback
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
        raise EngineError("nothing to undo")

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

    def restore_original(self) -> dict[str, Any]:
        pinned = [s for s in self.snapshots.list() if s["pinned"]]
        if not pinned:
            raise EngineError("HyprTheme has not changed anything yet")
        return self.restore(pinned[0]["id"])
