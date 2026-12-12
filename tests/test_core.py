"""Core tests. Run: python3 -m unittest discover -s tests

Every test runs against a throwaway HOME with live updates disabled, so the
real configs and the running session are never touched.
"""

from __future__ import annotations

import json
import os
import shutil
import tempfile
import unittest
from pathlib import Path
from unittest import mock

USER_LUA = 'hl.config({ general = { border_size = 2 } })\nhl.bind("SUPER + Q", hl.dsp.exec_cmd("kitty"))\n'
USER_WAYBAR = "* { font-size: 13px; }\nwindow#waybar { background: transparent; }\n"
USER_KITTY = "font_family DejaVu Sans Mono\nbackground_opacity 0.9\n"
USER_GTK = "[Settings]\ngtk-cursor-theme-name=Reisen\ngtk-cursor-theme-size=24\n"


class Sandbox(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="hyprtheme-test-"))
        self.env = mock.patch.dict(os.environ, {
            "HOME": str(self.tmp), "XDG_CONFIG_HOME": str(self.tmp / ".config"),
            "XDG_DATA_HOME": str(self.tmp / ".local/share"), "HYPRTHEME_NO_LIVE": "1",
        })
        self.env.start()
        cfg = self.tmp / ".config"
        for rel, text in {"hypr/hyprland.lua": USER_LUA, "waybar/style.css": USER_WAYBAR,
                          "kitty/kitty.conf": USER_KITTY, "gtk-3.0/settings.ini": USER_GTK}.items():
            (cfg / rel).parent.mkdir(parents=True, exist_ok=True)
            (cfg / rel).write_text(text)
        # Pretend every app is installed so all integrations run.
        self.which = mock.patch("hyprtheme.integrations.base.which", lambda c: f"/usr/bin/{c}")
        self.which2 = mock.patch("hyprtheme.integrations.system.which", lambda c: f"/usr/bin/{c}")
        self.which.start()
        self.which2.start()
        from hyprtheme.core.engine import Engine
        self.engine = Engine()

    def tearDown(self) -> None:
        self.which.stop()
        self.which2.stop()
        self.env.stop()
        shutil.rmtree(self.tmp)

    def cfg(self, rel: str) -> Path:
        return self.tmp / ".config" / rel


class ColorTests(unittest.TestCase):
    def test_roundtrip(self):
        from hyprtheme.core import color
        self.assertEqual(color.normalize("#ABC"), "#aabbcc")
        for c in ("#88c0d0", "#1e1e2e", "#ff0000"):
            h, s, l = color.to_hsl(c)
            back = color.from_hsl(h, s, l)
            self.assertTrue(all(abs(x - y) <= 1 for x, y in zip(color.to_rgb(c), color.to_rgb(back))))

    def test_harmony_and_scheme(self):
        from hyprtheme.core import color
        for mode in color.HARMONIES:
            self.assertTrue(all(color.is_color(c) for c in color.harmony("#7aa2f7", mode)))
        s = color.scheme_from_accent("#7aa2f7")
        self.assertGreater(color.contrast(s["text"], s["background"]), 7)
        self.assertEqual(len(color.terminal_palette(s)), 16)


class ThemeTests(Sandbox):
    def test_normalize_clamps_and_fills(self):
        from hyprtheme.core.theme import normalize_theme
        t = normalize_theme({"name": "x", "appearance": {"rounding": 999, "blur_enabled": "no"},
                             "animations": {"bezier": "nope"}, "colors": {"accent": "f00"}, "junk": 1})
        self.assertEqual(t["appearance"]["rounding"], 40)
        self.assertFalse(t["appearance"]["blur_enabled"])
        self.assertEqual(t["animations"]["bezier"], "smooth")
        self.assertEqual(t["colors"]["accent"], "#ff0000")
        self.assertNotIn("junk", t)
        self.assertEqual(t["colors"]["background"], "#1e1e2e")

    def test_presets_valid(self):
        from hyprtheme.core.store import ThemeStore
        names = {t["name"] for t in ThemeStore().list() if t["builtin"]}
        self.assertEqual(names, {"Nord", "Catppuccin Mocha", "Tokyo Night", "Gruvbox Dark", "Dracula", "Rosé Pine"})


class StoreTests(Sandbox):
    def test_auto_names_duplicate_export_import(self):
        st = self.engine.store
        nord = st.load(st.find("nord"))
        a = st.save(nord)
        b = st.save(nord)
        self.assertEqual(st.load(a)["name"], "Theme 1")
        self.assertEqual(st.load(b)["name"], "Theme 2")
        d = st.duplicate(a)
        self.assertEqual(st.load(d)["name"], "Theme 1 (copy)")
        out = st.export(a, self.tmp)
        imp = st.import_file(out)
        self.assertEqual(st.load(imp)["name"], "Theme 1 (import)")
        st.rename(a, "Моя")
        self.assertEqual(st.find("моя"), a)
        st.delete(a)
        with self.assertRaises(Exception):
            st.load(a)
        with self.assertRaises(Exception):
            st.delete("builtin:nord")


class EngineTests(Sandbox):
    def snapshot_of_configs(self) -> dict[str, bytes]:
        root = self.tmp / ".config"
        return {str(p.relative_to(root)): p.read_bytes() for p in root.rglob("*") if p.is_file()}

    def test_apply_keeps_user_config_and_undo_restores_bytes(self):
        before = self.snapshot_of_configs()
        theme = self.engine.store.load("builtin:nord")
        res = self.engine.apply(theme, "builtin:nord")
        errors = [r for r in res["results"] if r["error"]]
        self.assertEqual(errors, [])

        lua = self.cfg("hypr/hyprland.lua").read_text()
        self.assertTrue(lua.startswith(USER_LUA))  # user's config untouched, block appended
        self.assertIn("pcall(dofile", lua)
        ours = self.cfg("hypr/hyprtheme.lua").read_text()
        self.assertIn('rgba(88c0d0ff)', ours)
        self.assertIn('hl.curve("hyprtheme"', ours)
        self.assertIn(USER_WAYBAR, self.cfg("waybar/style.css").read_text())
        self.assertIn("include hyprtheme.conf", self.cfg("kitty/kitty.conf").read_text())
        self.assertIn("color15 #eceff4", self.cfg("kitty/hyprtheme.conf").read_text())
        ini = self.cfg("gtk-3.0/settings.ini").read_text()
        self.assertIn("gtk-cursor-theme-name=Reisen", ini)
        self.assertIn("gtk-application-prefer-dark-theme=1", ini)
        self.assertTrue(self.cfg("rofi/hyprtheme.rasi").exists())

        # applying twice doesn't duplicate the managed block
        self.engine.apply(self.engine.store.load("builtin:dracula"), "builtin:dracula")
        self.assertEqual(self.cfg("hypr/hyprland.lua").read_text().count(">>> hyprtheme >>>"), 1)
        self.assertEqual(self.engine.current_theme()["name"], "Dracula")

        self.engine.undo()
        self.assertEqual(self.engine.current_theme()["name"], "Nord")
        self.engine.undo()
        self.assertIsNone(self.engine.current_theme())
        self.assertEqual(self.snapshot_of_configs(), before)  # byte-exact, created files removed

    def test_restore_original_and_restore_is_undoable(self):
        before = self.snapshot_of_configs()
        self.engine.apply(self.engine.store.load("builtin:nord"))
        self.engine.apply(self.engine.store.load("builtin:gruvbox-dark"))
        after = self.snapshot_of_configs()
        self.engine.restore_original()
        self.assertEqual(self.snapshot_of_configs(), before)
        # the restore made its own safety snapshot: restoring it brings Gruvbox back
        latest = self.engine.snapshots.list()[0]
        self.assertTrue(latest["label"].startswith("before restore"))
        self.engine.restore(latest["id"])
        self.assertEqual(self.snapshot_of_configs(), after)

    def test_missing_app_is_skipped(self):
        with mock.patch("hyprtheme.integrations.base.which",
                        lambda c: None if c == "kitty" else f"/usr/bin/{c}"):
            res = self.engine.apply(self.engine.store.load("builtin:nord"))
        kitty = next(r for r in res["results"] if r["name"] == "kitty")
        self.assertFalse(kitty["applied"])
        self.assertIn("not installed", kitty["skipped"])
        self.assertEqual(self.cfg("kitty/kitty.conf").read_text(), USER_KITTY)

    def test_disabled_integration_untouched(self):
        self.engine.set_enabled("waybar", False)
        self.engine.apply(self.engine.store.load("builtin:nord"))
        self.assertEqual(self.cfg("waybar/style.css").read_text(), USER_WAYBAR)

    def test_lua_gradient_border_is_a_table(self):
        from hyprtheme.integrations.hyprland import render_lua
        t = self.engine.store.load("builtin:tokyo-night")
        self.assertTrue(t["appearance"]["gradient_border"])
        lua = render_lua(t)
        self.assertIn('active_border = { colors = { "rgba(7aa2f7ff)", "rgba(bb9af7ff)" }, angle = 45 }', lua)
        self.assertNotIn("45deg", lua)
        t["appearance"]["gradient_border"] = False
        self.assertIn('active_border = "rgba(7aa2f7ff)"', render_lua(t))

    def test_eval_code_has_no_leading_dashes(self):
        from hyprtheme.integrations.hyprland import eval_code, render_lua
        code = eval_code(render_lua(self.engine.store.load("builtin:nord")))
        self.assertTrue(code.startswith("hl.config"))
        self.assertNotIn("\n--", code)

    def test_conf_mode(self):
        self.cfg("hypr/hyprland.lua").unlink()
        self.cfg("hypr/hyprland.conf").write_text("general {\n    border_size = 1\n}\n")
        self.engine.apply(self.engine.store.load("builtin:nord"))
        self.assertIn("source = ", self.cfg("hypr/hyprland.conf").read_text())
        self.assertIn("bezier = hyprtheme", self.cfg("hypr/hyprtheme.conf").read_text())

    def test_alacritty_with_user_general_untouched(self):
        self.cfg("alacritty").mkdir()
        user = '[general]\nlive_config_reload = true\n'
        self.cfg("alacritty/alacritty.toml").write_text(user)
        self.engine.apply(self.engine.store.load("builtin:nord"))
        self.assertEqual(self.cfg("alacritty/alacritty.toml").read_text(), user)


class TerminalTests(Sandbox):
    def test_new_terminals_written_and_undone(self):
        (self.tmp / ".bashrc").write_text("alias ll='ls -l'\n")
        self.cfg("ghostty").mkdir()
        self.cfg("ghostty/config").write_text("font-size = 12\n")
        home_before = {p: p.read_bytes() for p in self.tmp.rglob("*")
                       if p.is_file() and "hyprtheme" not in p.parts[-3:-1] and ".local" not in p.parts}
        self.engine.apply(self.engine.store.load("builtin:nord"))

        foot = self.cfg("foot/foot.ini").read_text()
        self.assertIn("[main]\ninclude=", foot)
        theme = self.cfg("foot/hyprtheme.ini").read_text()
        self.assertIn("background=2e3440", theme)
        self.assertIn("bright7=eceff4", theme)
        self.assertFalse(self.cfg("foot/.hyprtheme-probe.ini").exists())

        gh = self.cfg("ghostty/config").read_text()
        self.assertTrue(gh.startswith("font-size = 12\n"))
        self.assertIn("config-file = ?", gh)
        self.assertIn("palette = 15=#eceff4", self.cfg("ghostty/hyprtheme").read_text())

        self.assertIn('require("hyprtheme")(config)', self.cfg("wezterm/wezterm.lua").read_text())
        self.assertIn('background = "#2e3440"', self.cfg("wezterm/hyprtheme.lua").read_text())

        kdir = self.tmp / ".local/share/konsole"
        self.assertIn("ColorScheme=HyprTheme", (kdir / "HyprTheme.profile").read_text())
        self.assertIn("Color=46,52,64", (kdir / "HyprTheme.colorscheme").read_text())
        self.assertIn("DefaultProfile=HyprTheme.profile", self.cfg("konsolerc").read_text())

        rc = (self.tmp / ".bashrc").read_text()
        self.assertTrue(rc.startswith("alias ll='ls -l'\n"))
        self.assertIn("terminal-sequences", rc)
        self.assertFalse((self.tmp / ".zshrc").exists())

        self.engine.undo()
        after = {p: p.read_bytes() for p in self.tmp.rglob("*")
                 if p.is_file() and "hyprtheme" not in p.parts[-3:-1] and ".local" not in p.parts}
        self.assertEqual(after, home_before)

    def test_user_wezterm_and_konsole_profile_untouched(self):
        self.cfg("wezterm").mkdir()
        user = 'local config = {}\nconfig.font_size = 13\nreturn config\n'
        self.cfg("wezterm/wezterm.lua").write_text(user)
        self.cfg("konsolerc").write_text("[Desktop Entry]\nDefaultProfile=Mine.profile\n")
        res = self.engine.apply(self.engine.store.load("builtin:nord"))
        self.assertEqual(self.cfg("wezterm/wezterm.lua").read_text(), user)
        self.assertTrue(self.cfg("wezterm/hyprtheme.lua").exists())
        wez = next(r for r in res["results"] if r["name"] == "wezterm")
        self.assertIn('require("hyprtheme")', wez["live"])
        self.assertEqual(self.cfg("konsolerc").read_text(), "[Desktop Entry]\nDefaultProfile=Mine.profile\n")

    def test_osc_sequences(self):
        from hyprtheme.core.theme import normalize_theme
        from hyprtheme.integrations.terminals import osc_sequences
        seq = osc_sequences(normalize_theme(self.engine.store.load("builtin:nord")))
        self.assertIn("\033]4;15;#eceff4\033\\", seq)
        self.assertIn("\033]11;#2e3440\033\\", seq)


class ReapplyTests(Sandbox):
    def test_reapply_writes_nothing(self):
        self.engine.apply(self.engine.store.load("builtin:nord"))
        root = self.tmp / ".config"
        before = {p: p.read_bytes() for p in root.rglob("*") if p.is_file()}
        n = len(self.engine.snapshots.list())
        out = self.engine.reapply()
        self.assertIn("hyprland", out)
        self.assertEqual({p: p.read_bytes() for p in root.rglob("*") if p.is_file()}, before)
        self.assertEqual(len(self.engine.snapshots.list()), n)


class CliTests(Sandbox):
    def test_cli_flow(self):
        import contextlib
        import io
        from hyprtheme.cli import main
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(main(["apply", "tokyo night"]), 0)
            self.assertEqual(main(["save"]), 0)
            self.assertEqual(main(["list"]), 0)
            self.assertEqual(main(["history"]), 0)
            self.assertEqual(main(["undo"]), 0)
        text = out.getvalue()
        self.assertIn("Theme 1", text)
        self.assertIn("✓ hyprland", text)
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(main(["apply", "does-not-exist"]), 1)

class WallpaperTests(Sandbox):
    def make(self, rel: str) -> Path:
        p = self.tmp / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(b"img")
        return p

    def test_scan_skips_hidden_screenshots_and_non_images(self):
        from hyprtheme.core import wallpapers
        a = self.make("Pictures/a.jpg")
        b = self.make("Pictures/walls/b.webp")
        self.make("Pictures/.cache/c.png")
        self.make("Pictures/Screenshots/shot.png")
        self.make("Pictures/notes.txt")
        found = {w["path"] for w in wallpapers.scan([str(self.tmp / "Pictures")])}
        self.assertEqual(found, {str(a), str(b)})
        self.assertEqual(wallpapers.default_dirs(), [str(self.tmp / "Pictures")])

    def test_dirs_set_and_random_writes_no_config(self):
        a = self.make("walls/a.png")
        b = self.make("walls/b.png")
        e = self.engine
        e.set_wallpaper_dirs([str(self.tmp / "walls")])
        self.assertEqual(len(e.list_wallpapers()), 2)
        before = sorted(p for p in self.tmp.rglob("*") if p.is_file() and "hyprtheme" not in str(p))
        e.set_wallpaper(str(a))
        self.assertEqual(e.current_wallpaper(), str(a))
        self.assertEqual(e.random_wallpaper(), str(b))  # never the current one
        self.assertEqual(e.current_wallpaper(), str(b))
        after = sorted(p for p in self.tmp.rglob("*") if p.is_file() and "hyprtheme" not in str(p))
        self.assertEqual(before, after)
        self.assertEqual(e.snapshots.list(), [])

    def test_set_wallpaper_updates_applied_theme(self):
        from hyprtheme.core.engine import EngineError
        a = self.make("walls/a.png")
        e = self.engine
        e.apply(e.store.load("builtin:nord"), "builtin:nord")
        e.set_wallpaper(str(a))
        self.assertEqual(e.current_theme()["wallpaper"]["path"], str(a))
        with self.assertRaises(EngineError):
            e.set_wallpaper(str(self.tmp / "missing.png"))
        with self.assertRaises(EngineError):
            e.set_wallpaper(str(self.make("walls/readme.txt")))

    def test_gifs_are_found_and_marked_animated(self):
        from hyprtheme.core import wallpapers
        self.make("walls/still.png")
        self.make("walls/loop.GIF")
        found = {Path(w["path"]).name: w["animated"] for w in wallpapers.scan([str(self.tmp / "walls")])}
        self.assertEqual(found, {"still.png": False, "loop.GIF": True})

    def test_gif_set_with_awww(self):
        from hyprtheme.integrations import system
        g = self.make("walls/loop.gif")
        self.assertTrue(self.engine.wallpaper_animates())
        with mock.patch.object(system, "run", return_value=(True, "")) as run:
            self.assertEqual(self.engine.set_wallpaper(str(g)), "awww")
        self.assertEqual(run.call_args[0][0][:3], ["awww", "img", str(g)])
        self.assertEqual(self.engine.current_wallpaper(), str(g))

    def test_hyprpaper_refuses_gif_and_random_skips_it(self):
        from hyprtheme.core.engine import EngineError
        from hyprtheme.integrations import system
        a = self.make("walls/a.png")
        b = self.make("walls/b.png")
        self.make("walls/loop.gif")
        only_hyprpaper = lambda c: f"/usr/bin/{c}" if c == "hyprpaper" else None
        with mock.patch.object(system, "which", only_hyprpaper), \
             mock.patch.object(system, "run", return_value=(True, "")):
            e = self.engine
            self.assertFalse(e.wallpaper_animates())
            with self.assertRaises(EngineError):
                e.set_wallpaper(str(self.tmp / "walls/loop.gif"))
            e.set_wallpaper_dirs([str(self.tmp / "walls")])
            e.set_wallpaper(str(a))
            for _ in range(10):  # never the GIF
                expected = str(b) if e.current_wallpaper() == str(a) else str(a)
                self.assertEqual(e.random_wallpaper(), expected)

    def test_cli(self):
        from hyprtheme.cli import main
        self.make("walls/a.png")
        self.assertEqual(main(["wallpaper", "dirs", "add", str(self.tmp / "walls")]), 0)
        self.assertEqual(main(["wallpaper", "random"]), 0)
        self.assertEqual(main(["wallpaper"]), 0)
        self.assertEqual(main(["wallpaper", "dirs", "add"]), 2)


class PinterestTests(Sandbox):
    THUMB = "https://i.pinimg.com/236x/ab/cd/ef/abcdef123.jpg"

    def test_candidates_prefer_originals(self):
        from hyprtheme.core import wallpapers
        self.assertEqual(wallpapers.pinterest_candidates(self.THUMB),
                         ["https://i.pinimg.com/originals/ab/cd/ef/abcdef123.jpg",
                          "https://i.pinimg.com/originals/ab/cd/ef/abcdef123.gif",  # GIF pin
                          self.THUMB])
        gif = "https://i.pinimg.com/236x/ab/cd/ef/abcdef123.gif"
        self.assertEqual(wallpapers.pinterest_candidates(gif),
                         ["https://i.pinimg.com/originals/ab/cd/ef/abcdef123.gif", gif])
        orig = "https://i.pinimg.com/originals/ab/cd/ef/abcdef123.jpg"
        self.assertEqual(wallpapers.pinterest_candidates(orig), [orig])

    def test_download_falls_back_and_reuses_file(self):
        import io
        import urllib.error
        from unittest import mock
        from hyprtheme.core import wallpapers

        calls = []

        class Resp(io.BytesIO):
            headers = {"Content-Type": "image/png"}
            def __enter__(self): return self
            def __exit__(self, *a): return False

        def fake(req, timeout=0):
            calls.append(req.full_url)
            if "/originals/" in req.full_url:
                raise urllib.error.HTTPError(req.full_url, 403, "no", {}, None)
            return Resp(b"png-bytes")

        with mock.patch("urllib.request.urlopen", fake):
            p = wallpapers.download_pinterest(self.THUMB)
            again = wallpapers.download_pinterest(self.THUMB)
        self.assertEqual(p, self.tmp / "Pictures/Pinterest/abcdef123.png")
        self.assertEqual(p.read_bytes(), b"png-bytes")
        self.assertEqual(again, p)
        self.assertEqual(len(calls), 3)  # both originals failed, thumbnail used, second call cached
        with self.assertRaises(ValueError):
            wallpapers.download_pinterest("https://example.com/a.jpg")

    def test_gif_pin_downloads_the_animation(self):
        import io
        import urllib.error
        from unittest import mock
        from hyprtheme.core import wallpapers

        class Resp(io.BytesIO):
            headers = {"Content-Type": "image/gif"}
            def __enter__(self): return self
            def __exit__(self, *a): return False

        def fake(req, timeout=0):  # GIF pin: no .jpg original, only the .gif
            if req.full_url.endswith("/originals/ab/cd/ef/abcdef123.gif"):
                return Resp(b"GIF89a")
            raise urllib.error.HTTPError(req.full_url, 404, "no", {}, None)

        with mock.patch("urllib.request.urlopen", fake):
            p = wallpapers.download_pinterest(self.THUMB)
        self.assertEqual(p, self.tmp / "Pictures/Pinterest/abcdef123.gif")
        self.assertTrue(wallpapers.is_animated(p))

    def test_ensure_wallpaper_dir(self):
        e = self.engine
        (self.tmp / "Pictures/Pinterest").mkdir(parents=True)
        (self.tmp / "other").mkdir()
        e.set_wallpaper_dirs([str(self.tmp / "Pictures")])
        e.ensure_wallpaper_dir(str(self.tmp / "Pictures/Pinterest"))  # already covered
        self.assertEqual(e.wallpaper_dirs(), [str(self.tmp / "Pictures")])
        e.ensure_wallpaper_dir(str(self.tmp / "other"))
        self.assertEqual(e.wallpaper_dirs(), [str(self.tmp / "Pictures"), str((self.tmp / "other").resolve())])


class PinterestSearchTests(Sandbox):
    def test_color_word(self):
        from hyprtheme.core.wallpapers import color_word
        self.assertEqual(color_word("#f5a9c8")[0], "pink")
        self.assertEqual(color_word("#e0245e")[0], "pink")
        self.assertEqual(color_word("#d32f2f")[0], "red")
        self.assertEqual(color_word("#89b4fa")[0], "pastel blue")
        self.assertEqual(color_word("#1e66f5")[0], "blue")
        self.assertEqual(color_word("#a6e3a1")[0], "pastel green")
        self.assertEqual(color_word("#8839ef")[0], "purple")
        self.assertEqual(color_word("#000000")[0], "black")
        self.assertEqual(color_word("#808080")[0], "grey")

    def test_query_and_url(self):
        from hyprtheme.core import wallpapers as w
        self.assertEqual(w.pinterest_query("#d32f2f", "anime"), "red anime desktop wallpaper")
        self.assertEqual(w.pinterest_query("#d32f2f", "котики"), "red котики desktop wallpaper")
        self.assertEqual(w.pinterest_query("#d32f2f"), "red aesthetic desktop wallpaper")
        self.assertEqual(w.pinterest_search_url("red anime"),
                         "https://www.pinterest.com/search/pins/?q=red+anime")

    def test_saved_filters(self):
        e = self.engine
        self.assertEqual(e.pinterest_filters(), [])
        self.assertEqual(e.set_pinterest_filters(["nature", "bogus", "anime"]), ["anime", "nature"])
        self.assertEqual(e.pinterest_filters(), ["anime", "nature"])


class LanguageTests(Sandbox):
    def tearDown(self):
        from hyprtheme import i18n
        i18n.set_lang("en")
        super().tearDown()

    def test_default_english_and_saved(self):
        from hyprtheme import i18n
        from hyprtheme.core.engine import Engine
        self.assertEqual(self.engine.language(), "en")
        self.assertEqual(self.engine.set_language("de"), "en")  # unknown -> English
        self.engine.set_language("ru")
        self.assertEqual(Engine().language(), "ru")
        i18n.set_lang("ru")
        self.assertEqual(self.engine.store.next_auto_name(), "Тема 1")
        i18n.set_lang("en")
        self.assertEqual(self.engine.store.next_auto_name(), "Theme 1")


class SnapshotDeleteTests(Sandbox):
    def test_delete_and_clear_keep_original(self):
        from hyprtheme.core.engine import EngineError
        e = self.engine
        for name in ("nord", "dracula", "gruvbox-dark"):
            e.apply(e.store.load(f"builtin:{name}"), f"builtin:{name}")
        snaps = e.snapshots.list()
        self.assertEqual(len(snaps), 3)
        original = next(s for s in snaps if s["pinned"])
        with self.assertRaises(EngineError):
            e.delete_snapshot(original["id"])
        newest = snaps[0]["id"]
        e.delete_snapshot(newest)
        self.assertNotIn(newest, [s["id"] for s in e.snapshots.list()])
        self.assertNotIn(newest, e.state["undo"])
        self.assertEqual(e.clear_snapshots(), 1)
        self.assertEqual([s["id"] for s in e.snapshots.list()], [original["id"]])
        self.assertFalse(e.can_undo())
        e.restore_original()  # still works
        self.assertEqual(self.cfg("hypr/hyprland.lua").read_text(), USER_LUA)

    def test_delete_many_is_all_or_nothing(self):
        from hyprtheme.core.engine import EngineError
        e = self.engine
        for name in ("nord", "dracula", "gruvbox-dark", "rose-pine"):
            e.apply(e.store.load(f"builtin:{name}"), f"builtin:{name}")
        snaps = e.snapshots.list()
        original = next(s["id"] for s in snaps if s["pinned"])
        a, b = snaps[0]["id"], snaps[2]["id"]
        with self.assertRaises(EngineError):  # pinned in the list: nothing is deleted
            e.delete_snapshots([a, original])
        self.assertEqual(len(e.snapshots.list()), 4)
        self.assertEqual(e.delete_snapshots([a, b, a]), 2)
        left = [s["id"] for s in e.snapshots.list()]
        self.assertEqual(len(left), 2)
        self.assertNotIn(a, left)
        self.assertNotIn(b, left)
        self.assertFalse({a, b} & set(e.state["undo"]))

    def test_cli(self):
        from hyprtheme.cli import main
        e = self.engine
        e.apply(e.store.load("builtin:nord"), "builtin:nord")
        e.apply(e.store.load("builtin:dracula"), "builtin:dracula")
        e.apply(e.store.load("builtin:nord"), "builtin:nord")
        ids = [s["id"] for s in e.snapshots.list() if not s["pinned"]]
        self.assertEqual(main(["history", "delete", ids[0]]), 0)
        e.apply(e.store.load("builtin:dracula"), "builtin:dracula")
        ids = [s["id"] for s in e.snapshots.list() if not s["pinned"]]
        self.assertEqual(len(ids), 2)
        self.assertEqual(main(["history", "delete", *ids]), 0)
        self.assertEqual(len(e.snapshots.list()), 1)
        self.assertEqual(main(["history", "delete"]), 2)
        self.assertEqual(main(["history", "clear"]), 0)
        self.assertEqual(len(e.snapshots.list()), 1)


class DefaultTerminalTests(Sandbox):
    def _which(self, installed):
        return mock.patch("hyprtheme.integrations.default_terminal.which",
                          lambda c: f"/usr/bin/{c}" if c in installed else None)

    def test_bind_fallback_and_xdg_list(self):
        from hyprtheme.integrations import default_terminal as dt
        with self._which({"kitty", "foot"}):
            self.assertEqual(dt.current(), "kitty")
            ids = [c["id"] for c in dt.choices()]
            self.assertEqual(ids, ["kitty", "foot"])
            res = dt.set_default("foot")
            self.assertTrue(res["hyprland"])
            self.assertEqual(dt.current(), "foot")
        lua = (self.tmp / ".config/hypr/hyprland.lua").read_text()
        self.assertIn('hl.dsp.exec_cmd("foot")', lua)
        self.assertIn("border_size = 2", lua)
        xdg = (self.tmp / ".config/xdg-terminals.list").read_text()
        self.assertEqual(xdg.splitlines()[0], "org.codeberg.dnkl.foot.desktop")

    def test_lua_variable_is_rewritten(self):
        from hyprtheme.integrations import default_terminal as dt
        p = self.tmp / ".config/hypr/hyprland.lua"
        p.write_text('local terminal = "kitty"\nhl.bind("SUPER + Q", hl.dsp.exec_cmd(terminal))\n')
        with self._which({"kitty", "alacritty"}):
            from hyprtheme.core.engine import Engine
            e = Engine()
            e.set_default_terminal("alacritty")
            self.assertEqual(dt.current(), "alacritty")
        self.assertTrue(p.read_text().startswith('local terminal = "alacritty"'))
        self.assertEqual(len(e.snapshots.list()), 1)

    def test_conf_variable_and_uninstalled(self):
        from hyprtheme.integrations import default_terminal as dt
        hypr = self.tmp / ".config/hypr"
        (hypr / "hyprland.lua").unlink()
        (hypr / "hyprland.conf").write_text("$terminal = kitty  # mine\nbind = SUPER, Q, exec, $terminal\n")
        with self._which({"kitty", "wezterm"}):
            with self.assertRaises(ValueError):
                dt.set_default("foot")
            dt.set_default("wezterm")
            self.assertEqual(dt.current(), "wezterm")
        self.assertIn("$terminal = wezterm  # mine", (hypr / "hyprland.conf").read_text())


class ShareCodeTests(Sandbox):
    def test_round_trip_every_preset(self):
        from hyprtheme.core import sharecode
        from hyprtheme.core.engine import Engine
        e = Engine()
        for t in e.store.list():
            theme = e.store.load(t["id"])
            code = sharecode.encode(theme, "foot", ["wofi", "rofi"])
            self.assertTrue(code.startswith("HT1-"))
            self.assertEqual(code, sharecode.encode(theme, "foot", ["rofi", "wofi"]))  # deterministic
            d = sharecode.decode(code)
            self.assertEqual(d["theme"], theme)
            self.assertEqual(d["terminal"], "foot")
            self.assertEqual(d["disabled"], ["rofi", "wofi"])

    def test_fields_cover_the_schema(self):
        from hyprtheme.core import sharecode
        from hyprtheme.core.theme import DEFAULT_THEME

        def flat(d, p=""):
            for k, v in d.items():
                q = f"{p}.{k}" if p else k
                if isinstance(v, dict):
                    yield from flat(v, q)
                elif k != "schema":
                    yield q
        self.assertEqual(set(flat(DEFAULT_THEME)), set(sharecode.FIELDS))

    def test_damaged_codes_are_rejected(self):
        from hyprtheme.core import sharecode
        from hyprtheme.core.theme import DEFAULT_THEME
        code = sharecode.encode(DEFAULT_THEME)
        self.assertEqual(sharecode.decode(" " + code.replace("-", "-\n", 2) + " ")["theme"]["name"], "Untitled")
        i = len(code) - 3
        typo = code[:i] + ("2" if code[i] != "2" else "3") + code[i + 1:]
        for bad in ("", "hello", "HT9-abcde", typo, code + "0"):
            with self.assertRaises(sharecode.CodeError):
                sharecode.decode(bad)

    def test_adopt_terminal_and_integrations(self):
        from hyprtheme.core import sharecode
        from hyprtheme.core.engine import Engine
        from hyprtheme.integrations import default_terminal as dt
        with mock.patch("hyprtheme.integrations.default_terminal.which",
                        lambda c: f"/usr/bin/{c}" if c in {"kitty", "foot"} else None):
            e = Engine()
            e.set_enabled("waybar", False)
            res = e.adopt_code_settings(sharecode.decode(sharecode.encode(e.store.load("builtin:nord"), "foot", ["kitty"])))
            self.assertEqual(res["terminal"], "foot")
            self.assertEqual(dt.current(), "foot")
            self.assertEqual(sorted(res["toggled"]), ["kitty", "waybar"])
            self.assertFalse(e.enabled()["kitty"])
            self.assertTrue(e.enabled()["waybar"])
            self.assertEqual(e.share_code(e.store.load("builtin:nord")),
                             sharecode.encode(e.store.load("builtin:nord"), "foot", ["kitty"]))
            res = e.adopt_code_settings({"theme": {}, "terminal": "ghostty", "disabled": []})
            self.assertEqual(res["terminal_missing"], "ghostty")
            self.assertEqual(dt.current(), "foot")


if __name__ == "__main__":
    unittest.main()
