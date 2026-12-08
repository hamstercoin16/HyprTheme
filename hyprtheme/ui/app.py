"""Qt application bootstrap."""

from __future__ import annotations

import os
import sys
from pathlib import Path


def run() -> int:
    try:
        from PySide6.QtCore import QUrl
        from PySide6.QtGui import QGuiApplication, QIcon
        from PySide6.QtQml import QQmlApplicationEngine
    except ImportError:
        print("hyprtheme: PySide6 is required for the editor (sudo pacman -S pyside6).\n"
              "The command line works without it: hyprtheme --help", file=sys.stderr)
        return 1

    from .. import APP_NAME, __version__
    from .backend import Backend

    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    # Embedded browser for the Pinterest tab. Optional: without qt6-webengine
    # the tab shows how to install it. Must run before QGuiApplication.
    try:
        from PySide6.QtWebEngineQuick import QtWebEngineQuick
        QtWebEngineQuick.initialize()
        web_engine = True
    except ImportError:
        web_engine = False
    app = QGuiApplication(sys.argv)
    app.setApplicationName(APP_NAME)
    app.setApplicationVersion(__version__)
    app.setDesktopFileName("hyprtheme")  # Wayland app_id = class "hyprtheme"
    icon = Path(__file__).parent / "qml" / "icon.svg"
    if icon.exists():
        app.setWindowIcon(QIcon(str(icon)))

    backend = Backend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.rootContext().setContextProperty("webEngineAvailable", web_engine)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).parent / "qml" / "Main.qml")))
    if not engine.rootObjects():
        return 1
    app.aboutToQuit.connect(backend.shutdown)
    code = app.exec()
    # Tear QML down while `backend` still exists, so bindings don't fire on a
    # deleted context object during shutdown.
    del engine
    return code
