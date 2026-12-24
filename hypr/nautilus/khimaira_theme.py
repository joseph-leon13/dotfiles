"""Files (Nautilus) follows the desktop theme while it is open.

GTK reads ~/.config/gtk-4.0/gtk.css once, when an app starts. This extension reads the same colours
again whenever khimaira-theme switches, so open windows change without a restart.
Needs nautilus-python. install.sh links it into ~/.local/share/nautilus-python/extensions.
"""
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, Gio, GLib, GObject, Gtk, Nautilus  # noqa: E402

THEME = Path.home() / ".config/khimaira-theme"


class Follower:
    def __init__(self):
        self.provider = Gtk.CssProvider()
        # khimaira-theme writes `current` last, so the colours are complete when it changes.
        self.monitor = Gio.File.new_for_path(str(THEME / "current")).monitor_file(Gio.FileMonitorFlags.WATCH_MOVES, None)
        self.monitor.connect("changed", self.changed)
        self.timer = 0
        self.attached = False

    def changed(self, *_):
        # One switch causes several events.
        if not self.timer:
            self.timer = GLib.timeout_add(100, self.load)

    def load(self):
        self.timer = 0
        display = Gdk.Display.get_default()
        css = THEME / "gtk-4.0.css"
        if display and css.is_file():
            self.provider.load_from_path(str(css))
            if not self.attached:
                # Above gtk.css, which still holds the colours from when Files started.
                Gtk.StyleContext.add_provider_for_display(display, self.provider, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1)
                self.attached = True
        return GLib.SOURCE_REMOVE


follower = Follower()


class KhimairaTheme(GObject.GObject, Nautilus.MenuProvider):
    """Nautilus only keeps an extension that provides something. This one adds no menu entries."""

    def get_file_items(self, *_):
        return []

    def get_background_items(self, *_):
        return []
