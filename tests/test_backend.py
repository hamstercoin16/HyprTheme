"""UI backend tests (needs PySide6; skipped otherwise). Uses the same sandbox
as the core tests: temp HOME, live updates disabled."""

from __future__ import annotations

import os
import unittest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

try:
    from PySide6.QtCore import QEventLoop, QTimer
    from PySide6.QtGui import QGuiApplication
except ImportError:  # pragma: no cover
    QGuiApplication = None

from test_core import Sandbox


@unittest.skipIf(QGuiApplication is None, "PySide6 not installed")
class BackendTests(Sandbox):
    @classmethod
    def setUpClass(cls):
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def setUp(self):
        super().setUp()
        from hyprtheme.ui.backend import Backend
        self.b = Backend()
        self.toasts = []
        self.b.toast.connect(lambda m, k: self.toasts.append((k, m)))

    def wait_apply(self):
        loop = QEventLoop()
        self.b.busyChanged.connect(lambda: None if self.b.busy else loop.quit())
        QTimer.singleShot(10000, loop.quit)
        loop.exec()

    def test_edit_undo_redo_coalesce(self):
        b = self.b
        start = b.theme["appearance"]["rounding"]
        for v in (11, 12, 13, 14):  # one slider drag
            b.setValue("appearance.rounding", v)
        b.setValue("colors.accent", "#ff0000")
        self.assertTrue(b.dirty)
        b.undoEdit()
        self.assertEqual(b.theme["appearance"]["rounding"], 14)
        b.undoEdit()  # whole drag undone in one step
        self.assertEqual(b.theme["appearance"]["rounding"], start)
        b.redoEdit()
        self.assertEqual(b.theme["appearance"]["rounding"], 14)
        b.setValue("appearance.rounding", 999)  # clamped
        self.assertEqual(b.theme["appearance"]["rounding"], 40)

    def test_save_auto_names_and_overwrite(self):
        b = self.b
        b.setValue("appearance.rounding", 3)
        tid = b.saveTheme("")
        self.assertEqual(b.theme["name"], "Theme 1")
        self.assertFalse(b.dirty)
        b.setValue("appearance.rounding", 4)
        self.assertEqual(b.saveTheme(""), tid)  # user theme: overwrite in place
        b.loadTheme("builtin:nord")
        b.saveTheme("")
        self.assertEqual(b.theme["name"], "Theme 2")
        names = [t["name"] for t in b.themes if not t["builtin"]]
        self.assertEqual(sorted(names), ["Theme 1", "Theme 2"])

    def test_generate_scheme_and_terminal(self):
        b = self.b
        b.generateScheme("#7aa2f7", "triadic", True)
        self.assertEqual(b.theme["colors"]["accent"], "#7aa2f7")
        b.setTerminalAuto(False)
        b.setTerminalColor(1, "#123456")
        self.assertEqual(b.terminalColors()[1], "#123456")
        b.setTerminalAuto(True)
        self.assertEqual(b.theme["terminal"], [])

    def test_apply_then_undo_apply(self):
        b = self.b
        lua = self.cfg("hypr/hyprland.lua").read_text()
        b.loadTheme("builtin:tokyo-night")
        b.apply()
        self.wait_apply()
        self.assertEqual(b.appliedName, "Tokyo Night")
        self.assertIn("pcall(dofile", self.cfg("hypr/hyprland.lua").read_text())
        self.assertTrue(b.canUndoApply)
        self.assertEqual(len(b.snapshots), 1)
        self.assertFalse([t for t in self.toasts if t[0] == "error"], self.toasts)
        b.undoApply()
        self.assertEqual(self.cfg("hypr/hyprland.lua").read_text(), lua)
        self.assertEqual(b.appliedName, "")


if __name__ == "__main__":
    unittest.main()
