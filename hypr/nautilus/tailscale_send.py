"""Files (Nautilus): right-click files to send them to another of your computers with Tailscale.

The sending is done by Aether's desktop shell (apps/shell/share). Without it there is no menu entry.
Needs nautilus-python. install.sh links it into ~/.local/share/nautilus-python/extensions.
"""
import subprocess
import time
from pathlib import Path

from gi.repository import GObject, Nautilus

SHARE = Path.home() / "dev/khimaira-aether/apps/shell/share"
FRESH = 20


class TailscaleSend(GObject.GObject, Nautilus.MenuProvider):
    def __init__(self):
        super().__init__()
        self.names = []
        self.asked = 0

    def online(self):
        # Files asks on every selection, so one answer is used for a while.
        if time.monotonic() - self.asked > FRESH or not self.asked:
            try:
                done = subprocess.run([SHARE, "targets"], capture_output=True, text=True, timeout=2)
                self.names = done.stdout.split()
            except (OSError, subprocess.SubprocessError):
                self.names = []
            self.asked = time.monotonic()
        return self.names

    def get_file_items(self, *args):
        files = args[-1]
        # Tailscale sends files, not folders.
        if not files or any(file.is_directory() or not file.get_location().get_path() for file in files):
            return []
        names = self.online()
        if not names:
            return []
        paths = [file.get_location().get_path() for file in files]
        top = Nautilus.MenuItem(name="TailscaleSend::top", label="Send to Computer")
        menu = Nautilus.Menu()
        top.set_submenu(menu)
        for name in names:
            item = Nautilus.MenuItem(name=f"TailscaleSend::{name}", label=name)
            item.connect("activate", self.send, name, paths)
            menu.append_item(item)
        return [top]

    def send(self, _item, name, paths):
        subprocess.Popen([SHARE, "send", name, *paths], start_new_session=True)

    def get_background_items(self, *_):
        return []
