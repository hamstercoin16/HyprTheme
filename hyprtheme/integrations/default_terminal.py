"""The system's default terminal: which one SUPER+Q (and "open terminal"
menus) start.

Three places are kept in step:

* Hyprland: the user's own `local terminal = "…"` (hyprland.lua) or
  `$terminal = …` (hyprland.conf). If there is no such variable, binds that
  exec a known terminal directly are rewritten instead. Only that value is
  touched, the rest of the line stays as it was.
* xdg-terminal-exec: ~/.config/xdg-terminals.list, the chosen terminal's
  .desktop id goes first (used by gio, file managers, desktop entries with
  Terminal=true).
* gsettings org.gnome.desktop.default-applications.terminal, when the schema
  exists (GNOME/GTK apps).
"""

from __future__ import annotations

import re
import subprocess
from pathlib import Path

from .. import paths
from .base import run, which, write_text
from .hyprland import hypr_dir, mode

# id, title, binary, .desktop id
KNOWN: list[tuple[str, str, str, str]] = [
    ("kitty", "Kitty", "kitty", "kitty.desktop"),
    ("alacritty", "Alacritty", "alacritty", "Alacritty.desktop"),
    ("foot", "Foot", "foot", "org.codeberg.dnkl.foot.desktop"),
    ("ghostty", "Ghostty", "ghostty", "com.mitchellh.ghostty.desktop"),
    ("wezterm", "WezTerm", "wezterm", "org.wezfurlong.wezterm.desktop"),
    ("konsole", "Konsole", "konsole", "org.kde.konsole.desktop"),
    ("gnome-terminal", "GNOME Terminal", "gnome-terminal", "org.gnome.Terminal.desktop"),
    ("kgx", "GNOME Console", "kgx", "org.gnome.Console.desktop"),
    ("xfce4-terminal", "Xfce Terminal", "xfce4-terminal", "xfce4-terminal.desktop"),
    ("tilix", "Tilix", "tilix", "com.gexperts.Tilix.desktop"),
    ("terminator", "Terminator", "terminator", "terminator.desktop"),
    ("st", "st", "st", "st.desktop"),
    ("urxvt", "urxvt", "urxvt", "rxvt-unicode.desktop"),
    ("xterm", "XTerm", "xterm", "xterm.desktop"),
]
_BY_ID = {k[0]: k for k in KNOWN}
_BINARIES = {k[2] for k in KNOWN}

_LUA_VAR = re.compile(r'^(\s*local\s+terminal\s*=\s*)(["\'])([^"\']*)\2', re.M)
_CONF_VAR = re.compile(r'^(\s*\$terminal\s*=\s*)(\S[^#\n]*?)(\s*(?:#.*)?)$', re.M)
_LUA_BIND = re.compile(r'(exec_cmd\(\s*)(["\'])([\w.-]+)\2')
_CONF_BIND = re.compile(r'^(\s*bind\w*\s*=.*?,\s*exec\s*,\s*)([\w.-]+)(\s*(?:#.*)?)$', re.M)


def _main_config() -> Path:
    return hypr_dir() / ("hyprland.lua" if mode() == "lua" else "hyprland.conf")


def _xdg_list() -> Path:
    return paths.config_home() / "xdg-terminals.list"


def files() -> list[Path]:
    return [_main_config(), _xdg_list()]


def _from_hyprland() -> str:
    p = _main_config()
    if not p.is_file():
        return ""
    text = p.read_text(encoding="utf-8")
    if mode() == "lua":
        m = _LUA_VAR.search(text)
        if m:
            return m.group(3).split()[0] if m.group(3).strip() else ""
        for m in _LUA_BIND.finditer(text):
            if m.group(3) in _BINARIES:
                return m.group(3)
    else:
        m = _CONF_VAR.search(text)
        if m:
            return m.group(2).split()[0]
        for m in _CONF_BIND.finditer(text):
            if m.group(2) in _BINARIES:
                return m.group(2)
    return ""


def _from_xdg() -> str:
    p = _xdg_list()
    if not p.is_file():
        return ""
    by_desktop = {k[3]: k[0] for k in KNOWN}
    for line in p.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            return by_desktop.get(line.split(":")[0], "")
    return ""


def current() -> str:
    """Binary of the terminal Hyprland starts (falls back to xdg list)."""
    return _from_hyprland() or _from_xdg()


def choices() -> list[dict[str, object]]:
    """Known terminals: installed ones first, the current one marked."""
    cur = current()
    out = []
    for tid, title, binary, _ in KNOWN:
        installed = bool(which(binary))
        if installed or binary == cur:
            out.append({"id": tid, "title": title, "binary": binary,
                        "installed": installed, "current": binary == cur})
    if cur and cur not in _BINARIES:  # something custom the user set
        out.insert(0, {"id": cur, "title": cur, "binary": cur, "installed": bool(which(cur)), "current": True})
    return out


def _rewrite_hyprland(binary: str) -> bool | None:
    """Returns True if changed, False if already set, None if nothing to edit."""
    p = _main_config()
    if not p.is_file():
        return None
    text = p.read_text(encoding="utf-8")
    if mode() == "lua":
        new, n = _LUA_VAR.subn(lambda m: f"{m.group(1)}{m.group(2)}{binary}{m.group(2)}", text, count=1)
        if not n:
            new = _LUA_BIND.sub(
                lambda m: f"{m.group(1)}{m.group(2)}{binary}{m.group(2)}" if m.group(3) in _BINARIES else m.group(0),
                text)
            n = any(m.group(3) in _BINARIES for m in _LUA_BIND.finditer(text))
    else:
        new, n = _CONF_VAR.subn(lambda m: f"{m.group(1)}{binary}{m.group(3)}", text, count=1)
        if not n:
            new = _CONF_BIND.sub(
                lambda m: f"{m.group(1)}{binary}{m.group(3)}" if m.group(2) in _BINARIES else m.group(0), text)
            n = any(m.group(2) in _BINARIES for m in _CONF_BIND.finditer(text))
    if not n:
        return None
    return write_text(p, new)


def _rewrite_xdg(desktop: str) -> bool:
    p = _xdg_list()
    old = p.read_text(encoding="utf-8").splitlines() if p.is_file() else []
    rest = [l for l in old if l.strip().split(":")[0] != desktop]
    return write_text(p, "\n".join([desktop, *rest]).rstrip("\n") + "\n")


def _gsettings(binary: str) -> None:
    if not which("gsettings"):
        return
    schema = "org.gnome.desktop.default-applications.terminal"
    try:
        known = subprocess.run(["gsettings", "list-schemas"], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return
    if schema in known.split():
        run(["gsettings", "set", schema, "exec", binary])


def set_default(tid: str) -> dict[str, object]:
    """Make *tid* the system terminal. Returns {"changed": [...], "hyprland": bool}."""
    if tid not in _BY_ID:
        raise ValueError(f"unknown terminal: {tid}")
    _, _, binary, desktop = _BY_ID[tid]
    if not which(binary):
        raise ValueError(f"{binary} is not installed")
    changed: list[str] = []
    hypr = _rewrite_hyprland(binary)
    if hypr:
        changed.append(str(_main_config()))
    if _rewrite_xdg(desktop):
        changed.append(str(_xdg_list()))
    _gsettings(binary)
    if hypr:
        run(["hyprctl", "reload", "config-only"])
    return {"changed": changed, "hyprland": hypr is not None}
