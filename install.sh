#!/usr/bin/env bash
# Install HyprTheme for the current user (no root):
#   ~/.local/bin/hyprtheme                       -> launcher (symlink to this repo)
#   ~/.local/share/applications/hyprtheme.desktop
#   ~/.local/share/icons/hicolor/scalable/apps/hyprtheme.svg
# Optional:  ./install.sh --service   also enables a systemd user service that
#            re-applies the current theme to running apps at login.
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
BIN_DIR="$HOME/.local/bin"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
ICON_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps"
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
BIN="$BIN_DIR/hyprtheme"

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as your normal user, not root." >&2
    exit 1
fi

mkdir -p "$BIN_DIR" "$APP_DIR" "$ICON_DIR"
ln -sfn "$REPO/bin/hyprtheme" "$BIN"
sed "s|@BIN@|$BIN|" "$REPO/data/hyprtheme.desktop" > "$APP_DIR/hyprtheme.desktop"
cp "$REPO/data/hyprtheme.svg" "$ICON_DIR/hyprtheme.svg"
command -v update-desktop-database >/dev/null && update-desktop-database -q "$APP_DIR" || true

echo "✓ hyprtheme -> $BIN"
echo "✓ app menu entry and icon installed"

if [[ "${1:-}" == "--service" ]]; then
    mkdir -p "$UNIT_DIR"
    sed "s|@BIN@|$BIN|" "$REPO/data/hyprtheme.service" > "$UNIT_DIR/hyprtheme.service"
    systemctl --user daemon-reload
    systemctl --user enable hyprtheme.service
    echo "✓ systemd user service enabled (re-applies the theme at login)"
fi

if ! /usr/bin/python3 -c "import PySide6.QtQuick" 2>/dev/null; then
    echo
    echo "! The editor window needs PySide6:  sudo pacman -S pyside6"
    echo "  (the command line works without it: hyprtheme --help)"
fi

case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) echo; echo "! $BIN_DIR is not in your PATH. Add to your shell rc:  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

echo
echo "Run: hyprtheme"
