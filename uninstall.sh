#!/usr/bin/env bash
# Remove the launcher, menu entry, icon and service.
# Your saved themes and config snapshots in ~/.local/share/hyprtheme are kept;
# to put your configs back first, run:  hyprtheme restore original
set -euo pipefail

DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
UNIT="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/hyprtheme.service"

if [ -f "$UNIT" ]; then
    systemctl --user disable hyprtheme.service 2>/dev/null || true
    rm -f "$UNIT"
    systemctl --user daemon-reload || true
fi
rm -f "$HOME/.local/bin/hyprtheme" \
      "$DATA/applications/hyprtheme.desktop" \
      "$DATA/icons/hicolor/scalable/apps/hyprtheme.svg"

echo "✓ HyprTheme removed. Themes and snapshots kept in $DATA/hyprtheme"
