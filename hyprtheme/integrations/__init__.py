"""Registry of app integrations, in apply order."""

from __future__ import annotations

from .apps import Alacritty, Kitty, Rofi, Waybar, Wofi
from .base import Integration, Result
from .hyprland import Hyprland
from .system import Gtk, Kvantum, Wallpaper


def all_integrations() -> list[Integration]:
    return [Hyprland(), Waybar(), Kitty(), Alacritty(), Rofi(), Wofi(), Gtk(), Kvantum(), Wallpaper()]


__all__ = ["Integration", "Result", "all_integrations"]
