"""System-level look: GTK 3/4, Kvantum (Qt) and the wallpaper."""

from __future__ import annotations

import re
import subprocess
import time
from pathlib import Path
from typing import Any

from .. import paths
from .base import Integration, live_enabled, process_running, run, which, write_block, write_text

# ---------------------------------------------------------------- GTK


def set_ini_keys(text: str, section: str, values: dict[str, str]) -> str:
    """Set keys inside [section] of an INI file, keeping everything else."""
    lines = text.splitlines()
    out: list[str] = []
    in_sec = False
    seen: set[str] = set()
    found_sec = False

    def flush() -> None:
        for k, v in values.items():
            if k not in seen:
                out.append(f"{k}={v}")
                seen.add(k)

    for line in lines:
        m = re.match(r"^\s*\[(.+?)\]\s*$", line)
        if m:
            if in_sec:
                flush()
            in_sec = m.group(1) == section
            found_sec = found_sec or in_sec
            out.append(line)
            continue
        if in_sec:
            km = re.match(r"^\s*([\w-]+)\s*=", line)
            if km and km.group(1) in values:
                out.append(f"{km.group(1)}={values[km.group(1)]}")
                seen.add(km.group(1))
                continue
        out.append(line)
    if in_sec:
        flush()
    if not found_sec:
        if out and out[-1].strip():
            out.append("")
        out.append(f"[{section}]")
        flush()
    return "\n".join(out) + "\n"


class Gtk(Integration):
    name = "gtk"
    title = "GTK 3 / 4"
    binary = ""

    def available(self) -> bool:
        return True  # only writes files under ~/.config; gsettings is optional

    def _dirs(self) -> list[Path]:
        return [paths.config_home() / "gtk-3.0", paths.config_home() / "gtk-4.0"]

    def files(self, theme: dict[str, Any]) -> list[Path]:
        return [d / n for d in self._dirs() for n in ("settings.ini", "gtk.css")]

    def _settings(self, theme: dict[str, Any]) -> dict[str, str]:
        f, g = theme["fonts"], theme["gtk"]
        values = {
            "gtk-font-name": f"{f['ui']} {f['ui_size']}",
            "gtk-application-prefer-dark-theme": "1" if theme["dark"] else "0",
        }
        if g["theme"]:
            values["gtk-theme-name"] = g["theme"]
        if g["icon_theme"]:
            values["gtk-icon-theme-name"] = g["icon_theme"]
        if g["cursor_theme"]:
            values["gtk-cursor-theme-name"] = g["cursor_theme"]
            values["gtk-cursor-theme-size"] = str(g["cursor_size"])
        return values

    def _css(self, theme: dict[str, Any]) -> str:
        c = theme["colors"]
        pairs = {
            # libadwaita (GTK4) named colors
            "accent_color": c["accent"], "accent_bg_color": c["accent"], "accent_fg_color": c["background"],
            "window_bg_color": c["background"], "window_fg_color": c["text"],
            "view_bg_color": c["background"], "view_fg_color": c["text"],
            "headerbar_bg_color": c["surface"], "headerbar_fg_color": c["text"],
            "sidebar_bg_color": c["surface"], "sidebar_fg_color": c["text"],
            "card_bg_color": c["surface"], "card_fg_color": c["text"],
            "dialog_bg_color": c["surface"], "dialog_fg_color": c["text"],
            "popover_bg_color": c["surface"], "popover_fg_color": c["text"],
            "destructive_bg_color": c["urgent"], "success_color": c["success"],
            "warning_color": c["warning"], "error_color": c["urgent"],
            # GTK3 Adwaita
            "theme_bg_color": c["background"], "theme_fg_color": c["text"],
            "theme_base_color": c["background"], "theme_text_color": c["text"],
            "theme_selected_bg_color": c["accent"], "theme_selected_fg_color": c["background"],
        }
        return "\n".join(f"@define-color {k} {v};" for k, v in pairs.items())

    def write(self, theme: dict[str, Any]) -> list[str]:
        changed = []
        settings = self._settings(theme)
        css = self._css(theme)
        for d in self._dirs():
            ini = d / "settings.ini"
            old = ini.read_text(encoding="utf-8") if ini.is_file() else ""
            if write_text(ini, set_ini_keys(old, "Settings", settings)):
                changed.append(str(ini))
            if write_block(d / "gtk.css", css, comment="/*", end_comment="*/"):
                changed.append(str(d / "gtk.css"))
        return changed

    def reload(self, theme: dict[str, Any]) -> str:
        if not which("gsettings"):
            return "new GTK windows pick it up"
        f, g = theme["fonts"], theme["gtk"]
        schema = "org.gnome.desktop.interface"
        sets = [
            ("color-scheme", "prefer-dark" if theme["dark"] else "prefer-light"),
            ("font-name", f"{f['ui']} {f['ui_size']}"),
            ("monospace-font-name", f"{f['mono']} {f['mono_size']}"),
        ]
        if g["theme"]:
            sets.append(("gtk-theme", g["theme"]))
        if g["icon_theme"]:
            sets.append(("icon-theme", g["icon_theme"]))
        if g["cursor_theme"]:
            sets += [("cursor-theme", g["cursor_theme"]), ("cursor-size", str(g["cursor_size"]))]
        self._backup_gsettings([k for k, _ in sets])
        for key, val in sets:
            run(["gsettings", "set", schema, key, val])
        return "gsettings"

    # gsettings live outside files, so snapshots can't hold them. The values
    # from before HyprTheme's first change are kept here instead and put back
    # when the user restores the original configs (theme None).
    def _backup_file(self) -> Path:
        return paths.app_data() / "gsettings-original.json"

    def _backup_gsettings(self, keys: list[str]) -> None:
        import json
        import subprocess
        from .base import live_enabled
        if not live_enabled():
            return
        f = self._backup_file()
        saved = json.loads(f.read_text(encoding="utf-8")) if f.is_file() else {}
        missing = [k for k in keys if k not in saved]
        if not missing:
            return
        for k in missing:
            p = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", k],
                               capture_output=True, text=True, timeout=5)
            if p.returncode == 0:
                saved[k] = p.stdout.strip().strip("'")
        f.write_text(json.dumps(saved, indent=2), encoding="utf-8")

    def refresh(self, theme: dict[str, Any] | None) -> str:
        if theme is not None:
            return super().refresh(theme)
        import json
        f = self._backup_file()
        if not which("gsettings") or not f.is_file():
            return ""
        for k, v in json.loads(f.read_text(encoding="utf-8")).items():
            run(["gsettings", "set", "org.gnome.desktop.interface", k, v])
        return "gsettings restored"


# ---------------------------------------------------------------- Kvantum

class Kvantum(Integration):
    name = "kvantum"
    title = "Kvantum (Qt)"
    binary = "kvantummanager"

    def files(self, theme: dict[str, Any]) -> list[Path]:
        return [paths.config_home() / "Kvantum" / "kvantum.kvconfig"]

    def apply(self, theme: dict[str, Any]):  # type: ignore[override]
        r = super().apply(theme) if theme["kvantum"]["theme"] else None
        if r is None:
            from .base import Result
            r = Result(self.name, skipped="no Kvantum theme chosen" if self.available()
                       else "kvantummanager not installed")
        return r

    def write(self, theme: dict[str, Any]) -> list[str]:
        p = self.files(theme)[0]
        old = p.read_text(encoding="utf-8") if p.is_file() else ""
        new = set_ini_keys(old, "General", {"theme": theme["kvantum"]["theme"]})
        return [str(p)] if write_text(p, new) else []

    def reload(self, theme: dict[str, Any]) -> str:
        return "new Qt windows pick it up"


# ---------------------------------------------------------------- Wallpaper

class Wallpaper(Integration):
    """awww / swww (same CLI) or hyprpaper, whichever is installed."""

    name = "wallpaper"
    title = "Wallpaper"

    def backend(self) -> str:
        for b in ("awww", "swww"):
            if which(b):
                return b
        return "hyprpaper" if which("hyprpaper") else ""

    @property
    def binary(self) -> str:  # type: ignore[override]
        return self.backend() or "awww"

    def available(self) -> bool:
        return bool(self.backend())

    def animates(self) -> bool:
        """Whether the daemon plays animated GIFs (awww/swww do, hyprpaper can't)."""
        return self.backend() in ("awww", "swww")

    def files(self, theme: dict[str, Any]) -> list[Path]:
        if self.backend() == "hyprpaper":
            return [paths.config_home() / "hypr" / "hyprpaper.conf"]
        return []

    def apply(self, theme: dict[str, Any]):  # type: ignore[override]
        from .base import Result
        wp = theme["wallpaper"]["path"]
        if wp and not Path(wp).expanduser().is_file():
            return Result(self.name, skipped=f"file not found: {wp}")
        if not wp:
            return Result(self.name, skipped="no wallpaper in theme")
        return super().apply(theme)

    def write(self, theme: dict[str, Any]) -> list[str]:
        if self.backend() != "hyprpaper":
            return []  # awww/swww remember the last image themselves
        wp = str(Path(theme["wallpaper"]["path"]).expanduser())
        p = self.files(theme)[0]
        return [str(p)] if write_block(p, f"preload = {wp}\nwallpaper = ,{wp}") else []

    def reload(self, theme: dict[str, Any]) -> str:
        if not theme["wallpaper"]["path"]:
            return "no wallpaper in theme"
        return self.set_image(theme["wallpaper"]["path"], theme["wallpaper"]["transition"])

    def _ensure_daemon(self, b: str) -> None:
        """awww/swww need their daemon; start it if the session has none."""
        if not live_enabled() or process_running(f"{b}-daemon") or not which(f"{b}-daemon"):
            return
        subprocess.Popen([f"{b}-daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        for _ in range(20):  # wait up to ~2 s for its socket
            time.sleep(0.1)
            if run([b, "query"])[0]:
                return

    def query(self) -> str:
        """Image the daemon is showing now ("" if unknown). awww/swww only."""
        b = self.backend()
        if b not in ("awww", "swww") or not live_enabled():
            return ""
        ok, out = run([b, "query"], timeout=2)
        m = re.search(r"currently displaying: image: (.+)$", out, re.M) if ok else None
        return m.group(1).strip() if m else ""

    def set_image(self, path: str, transition: str = "grow") -> str:
        """Show *path* on every monitor right now. Writes no files."""
        wp = str(Path(path).expanduser())
        if not Path(wp).is_file():
            raise RuntimeError(f"file not found: {wp}")
        b = self.backend()
        if not b:
            raise RuntimeError("no wallpaper daemon: install awww, swww or hyprpaper")
        if Path(wp).suffix.lower() == ".gif" and not self.animates():
            from ..i18n import tr
            raise RuntimeError(tr("hyprpaper can't show GIFs: install awww (sudo pacman -S awww) for animated wallpapers",
                                  "hyprpaper не умеет GIF: для анимированных обоев установи awww (sudo pacman -S awww)"))
        if b in ("awww", "swww"):
            self._ensure_daemon(b)
            ok, out = run([b, "img", wp, "--transition-type", transition or "grow",
                           "--transition-duration", "1"])
        else:
            run(["hyprctl", "hyprpaper", "preload", wp])
            ok, out = run(["hyprctl", "hyprpaper", "wallpaper", f",{wp}"])
        if not ok:
            raise RuntimeError(f"{b}: {out}")
        return b
