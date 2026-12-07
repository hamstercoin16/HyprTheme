"""Config snapshots: the safety net.

Before HyprTheme changes any file, the engine calls `create()` with every path
it is about to touch. A snapshot stores a byte-exact copy of each file (or the
fact that it did not exist), plus the theme that was active. `restore()` puts
all of them back, so any apply can be rolled back, and so can a restore.

The very first snapshot is marked `pinned`: it holds the user's configs as they
were before HyprTheme ever touched them and is never pruned.
"""

from __future__ import annotations

import json
import shutil
import time
from pathlib import Path
from typing import Any, Iterable

from .. import paths

KEEP = 50  # unpinned snapshots kept


class SnapshotError(Exception):
    pass


def _manifest(sid: str) -> Path:
    return paths.snapshots_dir() / sid / "manifest.json"


class SnapshotManager:
    def create(self, files: Iterable[Path], label: str, theme: dict[str, Any] | None = None) -> str:
        files = sorted({Path(f) for f in files})
        root = paths.snapshots_dir()
        pinned = not any(root.iterdir())
        sid = time.strftime("%Y%m%d-%H%M%S")
        n = 1
        while (root / sid).exists():
            n += 1
            sid = time.strftime("%Y%m%d-%H%M%S") + f"-{n}"
        folder = root / sid
        (folder / "files").mkdir(parents=True)
        entries = []
        for i, f in enumerate(files):
            entry: dict[str, Any] = {"path": str(f), "existed": f.is_file()}
            if entry["existed"]:
                stored = f"{i:03d}-{f.name}"
                shutil.copy2(f, folder / "files" / stored)
                entry["stored"] = stored
            entries.append(entry)
        manifest = {
            "id": sid,
            "created": time.time(),
            "label": label,
            "pinned": pinned,
            "theme": theme,
            "files": entries,
        }
        (folder / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
        self.prune()
        return sid

    def list(self) -> list[dict[str, Any]]:
        out = []
        for d in paths.snapshots_dir().iterdir():
            m = d / "manifest.json"
            if m.is_file():
                try:
                    data = json.loads(m.read_text(encoding="utf-8"))
                except (OSError, json.JSONDecodeError):
                    continue
                theme = data.get("theme") or {}
                out.append({
                    "id": data["id"],
                    "created": data["created"],
                    "label": data.get("label", ""),
                    "pinned": bool(data.get("pinned")),
                    "theme_name": theme.get("name", ""),
                    "files": [e["path"] for e in data["files"]],
                })
        out.sort(key=lambda s: (s["created"], s["id"]), reverse=True)
        return out

    def get(self, sid: str) -> dict[str, Any]:
        m = _manifest(sid)
        if "/" in sid or not m.is_file():
            raise SnapshotError(f"no snapshot {sid}")
        return json.loads(m.read_text(encoding="utf-8"))

    def restore(self, sid: str) -> dict[str, Any]:
        """Put every file of snapshot *sid* back. Takes a safety snapshot of
        the current state first, so the restore itself can be undone.
        Returns the manifest (its "theme" is the theme that was active)."""
        data = self.get(sid)
        folder = paths.snapshots_dir() / sid / "files"
        self.create([Path(e["path"]) for e in data["files"]], f"before restore of {sid}",
                    _current_theme())
        for e in data["files"]:
            target = Path(e["path"])
            if e["existed"]:
                target.parent.mkdir(parents=True, exist_ok=True)
                tmp = target.with_name(target.name + ".hyprtheme-tmp")
                shutil.copy2(folder / e["stored"], tmp)
                tmp.replace(target)
            elif target.exists():
                target.unlink()
        return data

    def delete(self, sid: str) -> None:
        self.get(sid)
        shutil.rmtree(paths.snapshots_dir() / sid)

    def prune(self, keep: int = KEEP) -> None:
        unpinned = [s for s in self.list() if not s["pinned"]]
        for s in unpinned[keep:]:
            shutil.rmtree(paths.snapshots_dir() / s["id"], ignore_errors=True)


def _current_theme() -> dict[str, Any] | None:
    try:
        return json.loads(paths.state_file().read_text(encoding="utf-8")).get("theme")
    except (OSError, json.JSONDecodeError):
        return None
