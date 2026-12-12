"""Command line: `hyprtheme` opens the editor, subcommands script it."""

from __future__ import annotations

import argparse
import json
import sys
import time

from . import __version__


def _engine():
    from .core.engine import Engine
    return Engine()


def _print_results(res: dict) -> None:
    for r in res["results"]:
        if r["error"]:
            mark, info = "✗", r["error"]
        elif r["applied"]:
            mark, info = "✓", r["live"] or "written"
        else:
            mark, info = "–", r["skipped"]
        print(f"  {mark} {r['name']:<10} {info}")
    print(f"Snapshot {res['snapshot']} saved. Undo with: hyprtheme undo")


def cmd_list(a) -> int:
    e = _engine()
    cur = e.current_theme_id()
    for t in e.store.list():
        mark = "*" if t["id"] == cur else " "
        kind = "preset" if t["builtin"] else "mine"
        print(f"{mark} {t['name']:<28} {kind:<7} {t['id']}")
    return 0


def cmd_apply(a) -> int:
    e = _engine()
    tid = e.store.find(a.theme)
    theme = e.store.load(tid)
    print(f"Applying {theme['name']}…")
    _print_results(e.apply(theme, tid, only=a.only.split(",") if a.only else None))
    return 0


def cmd_current(a) -> int:
    t = _engine().current_theme()
    if not t:
        print("No theme applied by HyprTheme yet.")
        return 1
    print(json.dumps(t, indent=2, ensure_ascii=False) if a.json else t["name"])
    return 0


def cmd_save(a) -> int:
    e = _engine()
    t = e.current_theme()
    if not t:
        print("Nothing applied yet: apply a theme first.", file=sys.stderr)
        return 1
    tid = e.store.save(t, name=a.name)
    print(f"Saved as {e.store.load(tid)['name']} ({tid})")
    return 0


def cmd_reapply(a) -> int:
    for name, how in _engine().reapply().items():
        print(f"  {name:<10} {how}")
    return 0


def cmd_undo(a) -> int:
    res = _engine().undo()
    name = (res["theme"] or {}).get("name", "your original configs")
    print(f"Restored snapshot {res['snapshot']}: back to {name}.")
    return 0


def cmd_history(a) -> int:
    e = _engine()
    if a.action == "delete":
        if not a.id:
            print("usage: hyprtheme history delete <id> [<id> …]", file=sys.stderr)
            return 2
        n = e.delete_snapshots(a.id)
        print(f"Deleted {n} snapshot{'s' if n != 1 else ''}: {', '.join(a.id)}.")
        return 0
    if a.action == "clear":
        print(f"Deleted {e.clear_snapshots()} snapshots (the original configs are kept).")
        return 0
    snaps = e.snapshots.list()
    if not snaps:
        print("No snapshots yet.")
    for s in snaps:
        when = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(s["created"]))
        pin = " [original]" if s["pinned"] else ""
        before = s["theme_name"] or "original configs"
        print(f"{s['id']:<20} {when}  {s['label']:<32} state: {before}{pin}")
    return 0


def cmd_restore(a) -> int:
    e = _engine()
    res = e.restore_original() if a.snapshot == "original" else e.restore(a.snapshot)
    name = (res["theme"] or {}).get("name", "your original configs")
    print(f"Restored {res['snapshot']}: {name}.")
    return 0


def cmd_export(a) -> int:
    e = _engine()
    print(e.store.export(e.store.find(a.theme), a.file))
    return 0


def cmd_import(a) -> int:
    e = _engine()
    tid = e.store.import_file(a.file)
    print(f"Imported as {e.store.load(tid)['name']} ({tid})")
    return 0


def cmd_code(a) -> int:
    from pathlib import Path
    from .core import sharecode
    from .core.engine import EngineError
    e = _engine()
    if not a.code:
        t = e.current_theme()
        if not t:
            print("No theme applied by HyprTheme yet.")
            return 1
        print(e.share_code(t))
        return 0
    try:
        d = sharecode.decode(" ".join(a.code))
    except sharecode.CodeError as err:
        raise EngineError(f"bad scheme code: {err}") from err
    theme = d["theme"]
    wp = theme["wallpaper"]["path"]
    if wp and not Path(wp).expanduser().is_file():
        cur = e.current_theme()
        theme["wallpaper"]["path"] = cur["wallpaper"]["path"] if cur else ""
    res = e.adopt_code_settings(d)
    if res["terminal"]:
        print(f"Default terminal: {res['terminal']}")
    if res["terminal_missing"]:
        print(f"{res['terminal_missing']} is not installed, default terminal left as is")
    if res["toggled"]:
        print("Integrations switched: " + ", ".join(res["toggled"]))
    print(f"Applying {theme['name']}…")
    _print_results(e.apply(theme))
    return 0


def cmd_delete(a) -> int:
    e = _engine()
    e.store.delete(e.store.find(a.theme))
    print("Deleted.")
    return 0


def cmd_doctor(a) -> int:
    from .core import fonts
    from .integrations import hyprland
    e = _engine()
    print(f"HyprTheme {__version__}")
    print(f"Hyprland config: {hyprland.mode()} ({hyprland.hypr_dir()})")
    for s in e.status():
        state = "on " if s["enabled"] else "off"
        avail = "found" if s["available"] else "not found → skipped"
        print(f"  [{state}] {s['title']:<18} {avail}")
    from .integrations.terminals import detected_terminals
    other = detected_terminals()
    if other:
        print(f"Other terminals (colours via 'Any terminal'): {', '.join(other)}")
    print(f"Fonts installed: {len(fonts.installed())}")
    return 0


def cmd_toggle(a) -> int:
    _engine().set_enabled(a.integration, a.cmd == "enable")
    print(f"{a.integration}: {a.cmd}d")
    return 0


def cmd_wallpaper(a) -> int:
    e = _engine()
    act = a.action or "show"
    if act == "show":
        cur = e.current_wallpaper()
        print(cur or "No wallpaper set by HyprTheme yet.")
        return 0 if cur else 1
    if act == "set":
        how = e.set_wallpaper(a.file, a.transition)
        print(f"Wallpaper set via {how}: {a.file}")
        return 0
    if act == "random":
        while True:
            print(f"Wallpaper: {e.random_wallpaper(a.transition)}", flush=True)
            if not a.every:
                return 0
            time.sleep(max(a.every, 0.1) * 60)
    if act == "list":
        cur = e.current_wallpaper()
        for w in e.list_wallpapers():
            print(("* " if w["path"] == cur else "  ") + w["path"])
        return 0
    if act == "dirs":
        from .core import wallpapers
        if a.op in ("add", "remove") and not a.dir:
            print(f"usage: hyprtheme wallpaper dirs {a.op} <folder>", file=sys.stderr)
            return 2
        if a.op == "add":
            e.add_wallpaper_dir(a.dir)
        elif a.op == "remove":
            e.remove_wallpaper_dir(a.dir)
        elif a.op == "reset":
            e.set_wallpaper_dirs(wallpapers.default_dirs())
        for d in e.wallpaper_dirs():
            print(d)
        return 0
    return 2


def cmd_gui(a) -> int:
    from .ui.app import run
    return run()


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(prog="hyprtheme", description="Visual theme editor for Hyprland.")
    p.add_argument("--version", action="version", version=f"hyprtheme {__version__}")
    sub = p.add_subparsers(dest="cmd")
    sub.add_parser("gui", help="open the editor (default)").set_defaults(fn=cmd_gui)
    sub.add_parser("list", help="list presets and saved themes").set_defaults(fn=cmd_list)
    s = sub.add_parser("apply", help="apply a theme by name")
    s.add_argument("theme")
    s.add_argument("--only", help="comma-separated integrations, e.g. hyprland,kitty")
    s.set_defaults(fn=cmd_apply)
    s = sub.add_parser("current", help="show the applied theme")
    s.add_argument("--json", action="store_true")
    s.set_defaults(fn=cmd_current)
    s = sub.add_parser("save", help="save the applied theme (auto-named \"Theme N\" without a name)")
    s.add_argument("name", nargs="?")
    s.set_defaults(fn=cmd_save)
    sub.add_parser("undo", help="roll configs back to before the last apply").set_defaults(fn=cmd_undo)
    sub.add_parser("reapply", help="refresh running apps with the current theme (no file changes)"
                   ).set_defaults(fn=cmd_reapply)
    s = sub.add_parser("history", help="list config snapshots; delete one or clear them")
    s.add_argument("action", nargs="?", choices=["delete", "clear"])
    s.add_argument("id", nargs="*", help="snapshot ids for delete")
    s.set_defaults(fn=cmd_history)
    s = sub.add_parser("restore", help="restore a snapshot id, or 'original'")
    s.add_argument("snapshot")
    s.set_defaults(fn=cmd_restore)
    s = sub.add_parser("export", help="export a theme to a JSON file")
    s.add_argument("theme")
    s.add_argument("file")
    s.set_defaults(fn=cmd_export)
    s = sub.add_parser("import", help="import a theme JSON file")
    s.add_argument("file")
    s.set_defaults(fn=cmd_import)
    s = sub.add_parser("code", help="print the scheme code of the applied setup, or apply one")
    s.add_argument("code", nargs="*", help="a code like HT1-…; omit to print the current one")
    s.set_defaults(fn=cmd_code)
    s = sub.add_parser("delete", help="delete a saved theme")
    s.add_argument("theme")
    s.set_defaults(fn=cmd_delete)
    sub.add_parser("doctor", help="show detected apps and integrations").set_defaults(fn=cmd_doctor)
    w = sub.add_parser("wallpaper", help="change the desktop wallpaper right now")
    w.set_defaults(fn=cmd_wallpaper, action=None)
    wsub = w.add_subparsers(dest="action")
    s = wsub.add_parser("set", help="set an image as wallpaper")
    s.add_argument("file")
    s.add_argument("--transition", help="awww/swww transition: grow, wipe, fade, wave, outer, simple…")
    s = wsub.add_parser("random", help="random image from the wallpaper folders")
    s.add_argument("--every", type=float, metavar="MIN",
                   help="keep running and change it every MIN minutes (slideshow)")
    s.add_argument("--transition")
    wsub.add_parser("list", help="images found in the wallpaper folders")
    s = wsub.add_parser("dirs", help="show or change the wallpaper folders")
    s.add_argument("op", nargs="?", choices=["add", "remove", "reset"])
    s.add_argument("dir", nargs="?")
    for name in ("enable", "disable"):
        s = sub.add_parser(name, help=f"{name} an integration")
        s.add_argument("integration")
        s.set_defaults(fn=cmd_toggle)

    a = p.parse_args(argv)
    if not a.cmd:
        return cmd_gui(a)
    try:
        return a.fn(a)
    except Exception as e:  # turn known errors into a clean message
        from .core.engine import EngineError
        from .core.snapshots import SnapshotError
        from .core.store import StoreError
        if isinstance(e, (EngineError, SnapshotError, StoreError)):
            print(f"hyprtheme: {e}", file=sys.stderr)
            return 1
        raise
