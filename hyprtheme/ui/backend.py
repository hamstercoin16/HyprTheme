"""Bridge between QML and the engine.

The UI edits a *draft* theme held here. Nothing on disk changes until
apply() — except in Live mode, where window-manager values are pushed to the
running Hyprland through hyprctl (no files written) and reverted if the user
leaves without applying.
"""

from __future__ import annotations

import copy
import random
import threading
import time
from pathlib import Path
from typing import Any

from PySide6.QtCore import Property, QObject, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QFontDatabase, QGuiApplication

from .. import i18n
from ..core import color, fonts, sharecode, wallpapers
from ..core.engine import Engine
from ..core.theme import BEZIERS, WINDOW_STYLES, WORKSPACE_STYLES, normalize_theme, set_value
from ..i18n import tr

LIVE_SECTIONS = ("appearance.", "animations.", "colors.border_active", "colors.border_inactive",
                 "colors.accent2")


def _path_from(url_or_path: Any) -> str:
    if isinstance(url_or_path, QUrl):
        return url_or_path.toLocalFile()
    s = str(url_or_path)
    return QUrl(s).toLocalFile() if s.startswith("file:") else s


class Backend(QObject):
    themeChanged = Signal()
    themesChanged = Signal()
    snapshotsChanged = Signal()
    integrationsChanged = Signal()
    terminalChanged = Signal()
    stateChanged = Signal()
    busyChanged = Signal()
    toast = Signal(str, str)          # message, kind: info | ok | error
    applied = Signal("QVariantList")  # integration results
    wallpapersChanged = Signal()
    _wallpaperDone = Signal(str, str)  # path, error ("" = ok); from a worker thread
    _pinDone = Signal(str, str, bool)  # path, error, apply; from a worker thread
    pinBusyChanged = Signal()
    pinterestFiltersChanged = Signal()
    pinterestOpen = Signal(str)       # search URL for the Pinterest tab
    languageChanged = Signal()
    shareCodeChanged = Signal()

    def __init__(self) -> None:
        super().__init__()
        self.engine = Engine()
        i18n.set_lang(self.engine.language())
        current = self.engine.current_theme()
        self._theme_id = self.engine.current_theme_id()
        if current is None:
            self._theme_id = "builtin:catppuccin-mocha"
            current = self.engine.store.load(self._theme_id)
        self._theme = current
        self._baseline = copy.deepcopy(current)
        self._undo: list[dict[str, Any]] = []
        self._redo: list[dict[str, Any]] = []
        self._last_edit = ("", 0.0)
        self._live = False
        self._live_dirty = False  # Hyprland shows values that are not on disk
        self._busy = False
        self._live_timer = QTimer(self)
        self._live_timer.setSingleShot(True)
        self._live_timer.setInterval(120)
        self._live_timer.timeout.connect(self._push_live)
        self.applied.connect(self._after_apply)
        self._wallpapers: list[dict[str, Any]] = []
        self._wp_busy = False
        self._current_wp = ""
        self._wallpaperDone.connect(self._after_wallpaper)
        self._pin_busy = 0
        self._pinDone.connect(self._after_pin)
        self._term_id: str | None = None
        self.terminalChanged.connect(self._forget_terminal)  # before the code is re-read
        for sig in (self.themeChanged, self.integrationsChanged, self.terminalChanged):
            sig.connect(self.shareCodeChanged)

    def _forget_terminal(self) -> None:
        self._term_id = None

    # ------------------------------------------------------------ properties
    @Property("QVariantMap", notify=themeChanged)
    def theme(self) -> dict[str, Any]:
        return self._theme

    @Property(str, notify=themeChanged)
    def themeId(self) -> str:
        return self._theme_id

    @Property(bool, notify=themeChanged)
    def dirty(self) -> bool:
        return self._theme != self._baseline

    @Property(bool, notify=themeChanged)
    def canUndoEdit(self) -> bool:
        return bool(self._undo)

    @Property(bool, notify=themeChanged)
    def canRedoEdit(self) -> bool:
        return bool(self._redo)

    @Property(bool, notify=stateChanged)
    def canUndoApply(self) -> bool:
        return self.engine.can_undo()

    @Property(str, notify=stateChanged)
    def appliedName(self) -> str:
        t = self.engine.current_theme()
        return t["name"] if t else ""

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._busy

    def _get_live(self) -> bool:
        return self._live

    def _set_live(self, on: bool) -> None:
        if on == self._live:
            return
        self._live = on
        if on:
            self._push_live()
        else:
            self._revert_live()
        self.stateChanged.emit()

    liveMode = Property(bool, _get_live, _set_live, notify=stateChanged)

    def _get_language(self) -> str:
        return i18n.lang()

    def _set_language(self, code: str) -> None:
        if code == i18n.lang():
            return
        i18n.set_lang(self.engine.set_language(code))
        self.languageChanged.emit()

    # Interface language: "en" (default) or "ru"; saved between runs.
    language = Property(str, _get_language, _set_language, notify=languageChanged)

    @Property("QVariantList", notify=themesChanged)
    def themes(self) -> list[dict[str, Any]]:
        return self.engine.store.list()

    @Property("QVariantList", notify=snapshotsChanged)
    def snapshots(self) -> list[dict[str, Any]]:
        out = []
        for s in self.engine.snapshots.list():
            s = dict(s)
            s["when"] = time.strftime("%d.%m.%Y %H:%M:%S", time.localtime(s["created"]))
            s["count"] = len(s.pop("files"))
            out.append(s)
        return out

    @Property("QVariantList", notify=integrationsChanged)
    def integrations(self) -> list[dict[str, Any]]:
        return self.engine.status()

    @Property("QVariantList", notify=terminalChanged)
    def terminalChoices(self) -> list[dict[str, Any]]:
        return self.engine.terminal_choices()

    # ------------------------------------------------------------ scheme codes
    @Property(str, notify=shareCodeChanged)
    def shareCode(self) -> str:
        """Code of the draft in the editor + terminal + integration switches."""
        if self._term_id is None:
            self._term_id = self.engine.current_terminal_id()
        disabled = [n for n, on in self.engine.enabled().items() if not on]
        return sharecode.encode(self._theme, self._term_id, disabled)

    @Slot(str)
    def copyText(self, text: str) -> None:
        QGuiApplication.clipboard().setText(text)
        self.toast.emit(tr("Copied", "Скопировано"), "ok")

    @Slot(result=str)
    def clipboardText(self) -> str:
        return QGuiApplication.clipboard().text()

    @Slot(str, result=bool)
    def loadCode(self, code: str) -> bool:
        """Put the scheme from *code* into the editor (unsaved draft, apply
        to see it) and take over its terminal and integration switches."""
        try:
            d = sharecode.decode(code)
        except sharecode.CodeError as e:
            self.toast.emit(tr(f"Bad scheme code: {e}", f"Неверный код схемы: {e}"), "error")
            return False
        theme = d["theme"]
        wp = theme["wallpaper"]["path"]
        if wp and not Path(wp).expanduser().is_file():  # someone else's file: keep ours
            theme["wallpaper"]["path"] = self._theme["wallpaper"]["path"]
        try:
            res = self.engine.adopt_code_settings(d)
        except Exception as e:
            self.toast.emit(str(e), "error")
            res = {"terminal": "", "terminal_missing": "", "toggled": []}
        self._theme_id = ""
        self._commit(theme)
        self._term_id = None
        self.integrationsChanged.emit()
        self.terminalChanged.emit()
        if res["terminal"]:
            self.snapshotsChanged.emit()
        msg = tr(f"Scheme “{theme['name']}” loaded — press Apply", f"Схема «{theme['name']}» загружена — нажми «Применить»")
        if res["terminal"]:
            msg += tr(f"; terminal: {res['terminal']}", f"; терминал: {res['terminal']}")
        if res["terminal_missing"]:
            msg += tr(f"; {res['terminal_missing']} is not installed, terminal left as is",
                      f"; {res['terminal_missing']} не установлен, терминал оставлен прежним")
        self.toast.emit(msg, "ok")
        return True

    @Slot(str)
    def setDefaultTerminal(self, tid: str) -> None:
        try:
            res = self.engine.set_default_terminal(tid)
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self.terminalChanged.emit()
        self.snapshotsChanged.emit()
        if res["hyprland"]:
            self.toast.emit(tr(f"Default terminal: {tid}", f"Терминал по умолчанию: {tid}"), "ok")
        else:
            self.toast.emit(tr(f"{tid} set for xdg-terminal-exec; no terminal variable found in the Hyprland config",
                               f"{tid} задан для xdg-terminal-exec; переменная терминала в конфиге Hyprland не найдена"), "info")

    @Property("QVariantList", constant=True)
    def fontFamilies(self) -> list[str]:
        return sorted(set(QFontDatabase.families()), key=str.lower)

    @Property("QVariantList", constant=True)
    def monoFamilies(self) -> list[str]:
        return sorted({f for f in QFontDatabase.families() if QFontDatabase.isFixedPitch(f)}, key=str.lower)

    @Property("QVariantMap", constant=True)
    def beziers(self) -> dict[str, list[float]]:
        return {k: list(v) for k, v in BEZIERS.items()}

    @Property("QVariantList", constant=True)
    def windowStyles(self) -> list[str]:
        return list(WINDOW_STYLES)

    @Property("QVariantList", constant=True)
    def workspaceStyles(self) -> list[str]:
        return list(WORKSPACE_STYLES)

    @Property("QVariantList", constant=True)
    def harmonies(self) -> list[str]:
        return list(color.HARMONIES)

    # ------------------------------------------------------------ editing
    def _commit(self, new: dict[str, Any], path: str = "", coalesce: bool = False) -> None:
        if new == self._theme:
            return
        now = time.monotonic()
        same = coalesce and path and self._last_edit[0] == path and now - self._last_edit[1] < 0.8
        if not same:
            self._undo.append(copy.deepcopy(self._theme))
            self._undo = self._undo[-200:]
        self._last_edit = (path, now)
        self._redo.clear()
        self._theme = new
        self.themeChanged.emit()
        if self._live and (not path or path.startswith(LIVE_SECTIONS)):
            self._live_timer.start()

    @Slot(str, "QVariant")
    def setValue(self, path: str, value: Any) -> None:
        try:
            self._commit(set_value(self._theme, path, value), path, coalesce=True)
        except (KeyError, ValueError) as e:
            self.toast.emit(tr(f"Invalid value {path}: {e}", f"Некорректное значение {path}: {e}"), "error")

    @Slot("QVariantMap")
    def setColors(self, colors: dict[str, str]) -> None:
        new = copy.deepcopy(self._theme)
        new["colors"].update({k: v for k, v in colors.items() if k in new["colors"]})
        self._commit(normalize_theme(new), "colors.")

    @Slot(int, str)
    def setTerminalColor(self, index: int, value: str) -> None:
        new = copy.deepcopy(self._theme)
        term = new["terminal"] or color.terminal_palette(new["colors"])
        term[index] = value
        new["terminal"] = term
        self._commit(normalize_theme(new), f"terminal.{index}", coalesce=True)

    @Slot(bool)
    def setTerminalAuto(self, auto: bool) -> None:
        new = copy.deepcopy(self._theme)
        new["terminal"] = [] if auto else color.terminal_palette(new["colors"])
        self._commit(normalize_theme(new), "terminal")

    @Slot(result="QVariantList")
    def terminalColors(self) -> list[str]:
        return self._theme["terminal"] or color.terminal_palette(self._theme["colors"])

    @Slot()
    def undoEdit(self) -> None:
        if self._undo:
            self._redo.append(self._theme)
            self._theme = self._undo.pop()
            self._last_edit = ("", 0.0)
            self.themeChanged.emit()
            if self._live:
                self._live_timer.start()

    @Slot()
    def redoEdit(self) -> None:
        if self._redo:
            self._undo.append(self._theme)
            self._theme = self._redo.pop()
            self.themeChanged.emit()
            if self._live:
                self._live_timer.start()

    @Slot()
    def resetEdits(self) -> None:
        self._commit(copy.deepcopy(self._baseline))

    # ------------------------------------------------------------ colors
    @Slot(str, result="QVariantMap")
    def colorInfo(self, value: str) -> dict[str, Any]:
        if not color.is_color(value):
            return {}
        h, s, l = color.to_hsl(value)
        r, g, b = color.to_rgb(value)
        return {"hex": color.normalize(value), "r": r, "g": g, "b": b,
                "h": round(h), "s": round(s), "l": round(l)}

    @Slot(float, float, float, result=str)
    def fromRgb(self, r: float, g: float, b: float) -> str:
        return color.from_rgb(r, g, b)

    @Slot(float, float, float, result=str)
    def fromHsl(self, h: float, s: float, l: float) -> str:
        return color.from_hsl(h, s, l)

    @Slot(str, result=bool)
    def isColor(self, value: str) -> bool:
        return color.is_color(value)

    @Slot(str, str, result="QVariantList")
    def harmony(self, base: str, mode: str) -> list[str]:
        try:
            return color.harmony(base, mode)
        except ValueError:
            return []

    @Slot(str, str, bool)
    def generateScheme(self, accent: str, mode: str, dark: bool) -> None:
        new = copy.deepcopy(self._theme)
        new["colors"] = color.scheme_from_accent(accent, mode, dark)
        new["dark"] = dark
        new["terminal"] = []
        self._commit(normalize_theme(new), "colors.")
        self.toast.emit(tr("Scheme generated", "Схема сгенерирована"), "ok")

    @Slot(str, str, result=float)
    def contrast(self, a: str, b: str) -> float:
        try:
            return round(color.contrast(a, b), 1)
        except ValueError:
            return 0.0

    @Slot(str, result=bool)
    def fontInstalled(self, family: str) -> bool:
        return fonts.is_installed(family)

    @Slot(str, bool, result=str)
    def fontFallback(self, family: str, mono: bool) -> str:
        return fonts.resolve(family, fonts.MONO_FALLBACKS if mono else fonts.UI_FALLBACKS)

    # ------------------------------------------------------------ themes
    @Slot(str)
    def loadTheme(self, theme_id: str) -> None:
        try:
            t = self.engine.store.load(theme_id)
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self._theme_id = theme_id
        self._commit(t)
        self._baseline = copy.deepcopy(t)
        self.themeChanged.emit()
        self.toast.emit(tr(f"Loaded theme “{t['name']}”", f"Загружена тема «{t['name']}»"), "info")

    @Slot(str, result=str)
    def saveTheme(self, name: str) -> str:
        """Save the draft. Empty name: overwrite the current user theme, or
        create "Theme N" when the current one is a preset."""
        try:
            overwrite = self._theme_id if self._theme_id.startswith("user:") and not name.strip() else None
            tid = self.engine.store.save(self._theme, name=name or None, theme_id=overwrite)
        except Exception as e:
            self.toast.emit(tr(f"Could not save: {e}", f"Не удалось сохранить: {e}"), "error")
            return ""
        saved = self.engine.store.load(tid)
        self._theme_id = tid
        self._theme = saved
        self._baseline = copy.deepcopy(saved)
        self.themeChanged.emit()
        self.themesChanged.emit()
        self.toast.emit(tr(f"Saved: “{saved['name']}”", f"Сохранено: «{saved['name']}»"), "ok")
        return tid

    @Slot(result=str)
    def nextAutoName(self) -> str:
        return self.engine.store.next_auto_name()

    @Slot(str)
    def duplicateTheme(self, theme_id: str) -> None:
        self._store_op(lambda: self.engine.store.duplicate(theme_id), tr("Theme duplicated", "Тема продублирована"))

    @Slot(str, str)
    def renameTheme(self, theme_id: str, name: str) -> None:
        self._store_op(lambda: self.engine.store.rename(theme_id, name), tr("Renamed", "Переименовано"))
        if theme_id == self._theme_id:
            self._theme = set_value(self._theme, "name", name)
            self._baseline = set_value(self._baseline, "name", name)
            self.themeChanged.emit()

    @Slot(str)
    def deleteTheme(self, theme_id: str) -> None:
        self._store_op(lambda: self.engine.store.delete(theme_id), tr("Theme deleted", "Тема удалена"))

    @Slot(str, "QVariant")
    def exportTheme(self, theme_id: str, dest: Any) -> None:
        self._store_op(lambda: self.engine.store.export(theme_id, _path_from(dest)), tr("Theme exported", "Тема экспортирована"))

    @Slot("QVariant")
    def importTheme(self, src: Any) -> None:
        def op() -> None:
            tid = self.engine.store.import_file(_path_from(src))
            self.loadTheme(tid)
        self._store_op(op, tr("Theme imported", "Тема импортирована"))

    def _store_op(self, fn, ok_msg: str) -> None:
        try:
            fn()
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self.themesChanged.emit()
        self.toast.emit(ok_msg, "ok")

    @Slot("QVariant")
    def setWallpaper(self, src: Any) -> None:
        self.setValue("wallpaper.path", _path_from(src))

    # ------------------------------------------------------------ wallpapers
    @Property("QVariantList", notify=wallpapersChanged)
    def wallpapers(self) -> list[dict[str, Any]]:
        return self._wallpapers

    @Property("QVariantList", notify=wallpapersChanged)
    def wallpaperDirs(self) -> list[str]:
        return self.engine.wallpaper_dirs()

    @Property(str, notify=wallpapersChanged)
    def currentWallpaper(self) -> str:
        return self._current_wp

    @Property(str, notify=wallpapersChanged)
    def wallpaperBackend(self) -> str:
        return self.engine.wallpaper_backend()

    @Property(bool, notify=wallpapersChanged)
    def wallpaperAnimates(self) -> bool:
        return self.engine.wallpaper_animates()

    @Property(bool, notify=wallpapersChanged)
    def wallpaperBusy(self) -> bool:
        return self._wp_busy

    @Slot()
    def refreshWallpapers(self) -> None:
        self._wallpapers = self.engine.list_wallpapers()
        self._current_wp = self.engine.current_wallpaper()
        self.wallpapersChanged.emit()

    @Slot("QVariant")
    def addWallpaperDir(self, src: Any) -> None:
        try:
            self.engine.add_wallpaper_dir(_path_from(src))
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self.refreshWallpapers()

    @Slot(str)
    def removeWallpaperDir(self, d: str) -> None:
        self.engine.remove_wallpaper_dir(d)
        self.refreshWallpapers()

    @Slot("QVariant")
    def applyWallpaper(self, src: Any) -> None:
        """Put an image on the desktop right now (no snapshot, no config
        write) and use it as the draft theme's wallpaper."""
        self._run_wallpaper(lambda: self.engine.set_wallpaper(
            _path_from(src), self._theme["wallpaper"]["transition"]))

    @Slot()
    def randomWallpaper(self) -> None:
        self._run_wallpaper(lambda: self.engine.random_wallpaper(self._theme["wallpaper"]["transition"]))

    def _run_wallpaper(self, fn) -> None:
        if self._wp_busy:
            return
        self._wp_busy = True
        self.wallpapersChanged.emit()

        def work() -> None:
            try:
                fn()
                self._wallpaperDone.emit(self.engine.current_wallpaper(), "")
            except Exception as e:
                self._wallpaperDone.emit("", str(e))

        threading.Thread(target=work, daemon=True).start()

    # ------------------------------------------------------------ Pinterest
    @Property(bool, notify=pinBusyChanged)
    def pinBusy(self) -> bool:
        return self._pin_busy > 0

    @Property(str, constant=True)
    def pinterestDir(self) -> str:
        return str(wallpapers.pinterest_dir())

    @Slot(str, bool)
    def savePinterestImage(self, url: str, apply: bool) -> None:
        """Download a Pinterest image (original size) into the library;
        with *apply* also put it on the desktop."""
        self._pin_busy += 1
        self.pinBusyChanged.emit()

        def work() -> None:
            try:
                path = wallpapers.download_pinterest(url)
                self._pinDone.emit(str(path), "", apply)
            except Exception as e:
                self._pinDone.emit("", str(e), apply)

        threading.Thread(target=work, daemon=True).start()

    @Property("QVariantList", notify=languageChanged)
    def pinterestTopics(self) -> list[dict[str, str]]:
        return [{"key": k, "label": tr(en, ru)} for k, en, ru, _ in wallpapers.PIN_TOPICS]

    @Property("QVariantList", notify=pinterestFiltersChanged)
    def pinterestFilters(self) -> list[str]:
        return self.engine.pinterest_filters()

    @Slot("QVariantList")
    def setPinterestFilters(self, keys: list[Any]) -> None:
        self.engine.set_pinterest_filters([str(k) for k in keys])
        self.pinterestFiltersChanged.emit()

    @Slot(str, result=str)
    def colorName(self, hex_color: str) -> str:
        """Plain name of a colour in the interface language (the search
        itself always uses the English one)."""
        en, ru = wallpapers.color_word(hex_color)
        return tr(en, ru)

    @Slot("QVariantList", result=str)
    def pinterestSearch(self, extra: list[Any]) -> str:
        """Open a Pinterest search for wallpapers in the theme colour. The
        topic is one of the saved filters or *extra* (the user's own, one-off
        words), picked at random so every search shows something new."""
        topics = self.engine.pinterest_filters() + [str(x) for x in extra if str(x).strip()]
        topic = random.choice(topics) if topics else ""
        query = wallpapers.pinterest_query(self._theme["colors"]["accent"], topic)
        self.pinterestOpen.emit(wallpapers.pinterest_search_url(query))
        self.toast.emit(tr(f"Pinterest: searching “{query}”", f"Pinterest: ищу «{query}»"), "info")
        return query

    @Slot(str)
    def pinterestDownloaded(self, path: str) -> None:
        """A file saved by the browser's own download flow."""
        if wallpapers.is_image(Path(path)):
            self._after_pin(path, "", False, counted=False)

    @Slot(str)
    def copyText(self, text: str) -> None:
        QGuiApplication.clipboard().setText(text)
        self.toast.emit(tr("Copied", "Скопировано"), "info")

    def _after_pin(self, path: str, error: str, apply: bool, counted: bool = True) -> None:
        if counted:
            self._pin_busy -= 1
            self.pinBusyChanged.emit()
        if error:
            self.toast.emit(f"Pinterest: {error}", "error")
            return
        try:
            self.engine.ensure_wallpaper_dir(str(Path(path).parent))
        except Exception as e:
            self.toast.emit(str(e), "error")
        self.refreshWallpapers()
        if apply:
            self.applyWallpaper(path)
        else:
            self.toast.emit(tr(f"Saved to the library: {Path(path).name}", f"Сохранено в библиотеку: {Path(path).name}"), "ok")

    def _after_wallpaper(self, path: str, error: str) -> None:
        self._wp_busy = False
        if error:
            self.toast.emit(tr(f"Wallpaper: {error}", f"Обои: {error}"), "error")
        else:
            self._current_wp = path
            self.setValue("wallpaper.path", path)
            self.toast.emit(tr(f"Wallpaper: {Path(path).name}", f"Обои: {Path(path).name}"), "ok")
        self.wallpapersChanged.emit()

    # ------------------------------------------------------------ system
    def _set_busy(self, on: bool) -> None:
        self._busy = on
        self.busyChanged.emit()

    @Slot()
    def apply(self) -> None:
        if self._busy:
            return
        self._set_busy(True)
        theme, tid = copy.deepcopy(self._theme), self._theme_id

        def work() -> None:
            try:
                res = self.engine.apply(theme, tid)
                self.applied.emit(res["results"])
            except Exception as e:
                self.applied.emit([{"name": "engine", "error": str(e), "applied": False, "skipped": ""}])

        threading.Thread(target=work, daemon=True).start()

    def _after_apply(self, results: list[dict[str, Any]]) -> None:
        self._set_busy(False)
        self._live_dirty = False
        errors = [r for r in results if r.get("error")]
        done = [r["name"] for r in results if r.get("applied")]
        if errors:
            self.toast.emit(tr("Errors: ", "Ошибки: ") + "; ".join(f"{r['name']}: {r['error']}" for r in errors), "error")
        else:
            self.toast.emit(tr(f"Theme applied ({', '.join(done)})", f"Тема применена ({', '.join(done)})"), "ok")
        self._baseline = copy.deepcopy(self._theme)
        self.themeChanged.emit()
        self.stateChanged.emit()
        self.snapshotsChanged.emit()

    def _push_live(self) -> None:
        if self._live and self.engine.live_preview(self._theme):
            self._live_dirty = True

    def _revert_live(self) -> None:
        if self._live_dirty:
            self.engine.refresh_hyprland()
            self._live_dirty = False

    def _system_op(self, fn, ok: str) -> None:
        try:
            res = fn()
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self._live_dirty = False
        if res.get("theme"):
            self._theme = normalize_theme(res["theme"])
            self._baseline = copy.deepcopy(self._theme)
            self.themeChanged.emit()
        self.stateChanged.emit()
        self.snapshotsChanged.emit()
        self.toast.emit(ok, "ok")

    @Slot()
    def undoApply(self) -> None:
        self._system_op(self.engine.undo, tr("Configs rolled back to the previous version",
                                                       "Конфиги откатены к предыдущей версии"))

    @Slot(str)
    def restoreSnapshot(self, sid: str) -> None:
        self._system_op(lambda: self.engine.restore(sid), tr(f"Restored snapshot {sid}", f"Восстановлен снимок {sid}"))

    @Slot(str)
    def deleteSnapshot(self, sid: str) -> None:
        try:
            self.engine.delete_snapshot(sid)
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self.snapshotsChanged.emit()
        self.stateChanged.emit()
        self.toast.emit(tr(f"Snapshot {sid} deleted", f"Снимок {sid} удалён"), "ok")

    @Slot("QVariantList")
    def deleteSnapshots(self, sids: list[str]) -> None:
        try:
            n = self.engine.delete_snapshots([str(x) for x in sids])
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self.snapshotsChanged.emit()
        self.stateChanged.emit()
        self.toast.emit(tr(f"Snapshots deleted: {n}", f"Удалено снимков: {n}"), "ok")

    @Slot()
    def clearSnapshots(self) -> None:
        try:
            n = self.engine.clear_snapshots()
        except Exception as e:
            self.toast.emit(str(e), "error")
            return
        self.snapshotsChanged.emit()
        self.stateChanged.emit()
        self.toast.emit(tr(f"Snapshots deleted: {n}", f"Удалено снимков: {n}"), "ok")

    @Slot()
    def restoreOriginal(self) -> None:
        self._system_op(self.engine.restore_original, tr("Original configs restored",
                                                                  "Исходные конфиги восстановлены"))

    @Slot(str, bool)
    def setIntegrationEnabled(self, name: str, on: bool) -> None:
        self.engine.set_enabled(name, on)
        self.integrationsChanged.emit()

    @Slot()
    def shutdown(self) -> None:
        """Window closing: drop un-applied live changes."""
        self._live = False
        self._revert_live()

    @Slot(str, result=bool)
    def fileExists(self, p: str) -> bool:
        return bool(p) and Path(p).expanduser().is_file()
