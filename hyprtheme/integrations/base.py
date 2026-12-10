"""Shared machinery for app integrations.

Every integration only edits files in the user's home and only inside a
clearly marked block, so the user's own config around it is left untouched:

    # >>> hyprtheme >>>   (managed — do not edit)
    ...
    # <<< hyprtheme <<<

Removing the block (or restoring a snapshot) returns the file to the user's
original config.
"""

from __future__ import annotations

import os
import shutil
import subprocess
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

BEGIN = ">>> hyprtheme >>>"
END = "<<< hyprtheme <<<"


def which(cmd: str) -> str | None:
    return shutil.which(cmd)


def live_enabled() -> bool:
    """Tests set HYPRTHEME_NO_LIVE=1 so nothing touches the running session."""
    return os.environ.get("HYPRTHEME_NO_LIVE") != "1"


def run(args: list[str], timeout: float = 5) -> tuple[bool, str]:
    if not live_enabled():
        return True, "(live disabled)"
    try:
        p = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as e:
        return False, str(e)
    out = (p.stdout + p.stderr).strip()
    # hyprctl exits 0 even when the Lua it evaluated failed.
    failed = p.returncode != 0 or out.startswith("error") or out.startswith("usage:")
    return not failed, out


def process_running(name: str) -> bool:
    if not which("pgrep"):
        return False
    try:
        return subprocess.run(["pgrep", "-x", name], capture_output=True, timeout=3).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def signal_process(name: str, sig: str) -> bool:
    if not live_enabled():
        return True
    if not which("pkill"):
        return False
    try:
        return subprocess.run(["pkill", f"-{sig}", "-x", name], capture_output=True, timeout=3).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def block(content: str, comment: str = "#", end_comment: str = "") -> str:
    tail = f" {end_comment}" if end_comment else ""
    return (f"{comment} {BEGIN} managed by HyprTheme, edits here are overwritten{tail}\n"
            f"{content.rstrip()}\n"
            f"{comment} {END}{tail}\n")


def replace_block(text: str, new_block: str, position: str = "end") -> str:
    """Replace the managed block in *text* or insert it at *position*
    ("end" or "start"). An empty *new_block* removes the block."""
    lines = text.splitlines(keepends=True)
    start = next((i for i, l in enumerate(lines) if BEGIN in l), None)
    end = next((i for i, l in enumerate(lines) if END in l and start is not None and i > start), None)
    if start is not None and end is not None:
        before, after = lines[:start], lines[end + 1:]
        return "".join(before) + new_block + "".join(after)
    if not new_block:
        return text
    if position == "start":
        return new_block + ("\n" if text and not text.startswith("\n") else "") + text
    sep = "" if not text or text.endswith("\n\n") else ("\n" if text.endswith("\n") else "\n\n")
    return text + sep + new_block


def write_text(path: Path, text: str) -> bool:
    """Atomic write. Returns True if the content changed."""
    old = path.read_text(encoding="utf-8") if path.is_file() else None
    if old == text:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".hyprtheme-tmp")
    tmp.write_text(text, encoding="utf-8")
    if path.exists():
        shutil.copymode(path, tmp)
    tmp.replace(path)
    return True


def write_block(path: Path, content: str, comment: str = "#", end_comment: str = "",
                position: str = "end") -> bool:
    old = path.read_text(encoding="utf-8") if path.is_file() else ""
    return write_text(path, replace_block(old, block(content, comment, end_comment), position))


@dataclass
class Result:
    name: str
    applied: bool = False
    skipped: str = ""           # reason, when not applied
    changed: list[str] = field(default_factory=list)
    live: str = ""              # how the running app was updated
    error: str = ""

    def as_dict(self) -> dict[str, Any]:
        return self.__dict__.copy()


class Integration:
    """Subclass contract.

    name        short id, shown in UI
    title       human readable
    binary      executable that must exist for the integration to run
    group       UI grouping ("terminal" for terminals, "" otherwise)
    """

    name = ""
    title = ""
    binary = ""
    group = ""

    def available(self) -> bool:
        return bool(self.binary and which(self.binary))

    def files(self, theme: dict[str, Any]) -> list[Path]:
        """Every file `write()` may create or modify (for snapshots)."""
        raise NotImplementedError

    def write(self, theme: dict[str, Any]) -> list[str]:
        """Write config. Return paths that changed."""
        raise NotImplementedError

    def reload(self, theme: dict[str, Any]) -> str:
        """Update the running app. Return a short description."""
        return ""

    def refresh(self, theme: dict[str, Any] | None) -> str:
        """Make the running app re-read its (just restored) config."""
        if theme is None:
            return ""
        try:
            return self.reload(theme)
        except Exception as e:
            return f"refresh failed: {e}"

    def apply(self, theme: dict[str, Any]) -> Result:
        r = Result(self.name)
        if not self.available():
            r.skipped = f"{self.binary} not installed"
            return r
        try:
            r.changed = self.write(theme)
            r.live = self.reload(theme)
            r.applied = True
        except Exception as e:  # one broken integration must not stop the rest
            r.error = f"{type(e).__name__}: {e}"
        return r
