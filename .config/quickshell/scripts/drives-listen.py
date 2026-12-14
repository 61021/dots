#!/usr/bin/env python3
"""External drives for the bar and Quick settings, straight from udisks over D-Bus.

One JSON line per real change (deflisten `drives`):
  [{"disk": "/dev/sdb", "name": "kw-archive", "mount": "/mnt/archive", "sub": "693 GB free"}]
Event-driven through udisks' object manager; free space is re-read every 30 s.
"""
import json
import os
import sys

from gi.repository import Gio, GLib

BUS = "org.freedesktop.UDisks2"
DRIVE = "org.freedesktop.UDisks2.Drive"
BLOCK = "org.freedesktop.UDisks2.Block"
FS = "org.freedesktop.UDisks2.Filesystem"


def prop(iface, name, default=None):
    v = iface.get_cached_property(name) if iface is not None else None
    return v.unpack() if v is not None else default


def cstr(b):
    return bytes(b).rstrip(b"\0").decode(errors="replace") if b else ""


def size(n):
    for unit, step in (("TB", 1e12), ("GB", 1e9), ("MB", 1e6)):
        if n >= step:
            v = n / step
            return f"{v:.0f} {unit}" if v >= 10 or v == int(v) else f"{v:.1f} {unit}"
    return f"{n} B"


class Drives:
    def __init__(self):
        self.loop = GLib.MainLoop()
        self.last = None
        self.pending = 0
        self.manager = Gio.DBusObjectManagerClient.new_for_bus_sync(
            Gio.BusType.SYSTEM, Gio.DBusObjectManagerClientFlags.NONE,
            BUS, "/org/freedesktop/UDisks2", None, None, None)
        for sig in ("object-added", "object-removed", "interface-added", "interface-removed",
                    "interface-proxy-properties-changed"):
            self.manager.connect(sig, lambda *_: self.schedule())

    def schedule(self):
        if not self.pending:
            self.pending = GLib.timeout_add(150, self.emit)

    def compute(self):
        drives, blocks = {}, []
        for obj in self.manager.get_objects():
            drive, block = obj.get_interface(DRIVE), obj.get_interface(BLOCK)
            if drive is not None:
                bus = prop(drive, "ConnectionBus", "")
                if (bus in ("usb", "sdio") or prop(drive, "Removable", False)) and prop(drive, "MediaAvailable", True):
                    drives[obj.get_object_path()] = drive
            if block is not None:
                blocks.append((block, obj.get_interface(FS)))
        rows = []
        for path, drive in sorted(drives.items()):
            mine = [(b, fs) for b, fs in blocks if prop(b, "Drive") == path and not prop(b, "HintIgnore", False)]
            if not mine:
                continue
            disk = min((cstr(prop(b, "Device")) for b, _ in mine), key=len)
            label = next((prop(b, "IdLabel", "") for b, _ in mine if prop(b, "IdLabel", "")), "")
            mounts = [cstr(m) for _, fs in mine if fs is not None for m in prop(fs, "MountPoints", [])]
            mount = mounts[0] if mounts else ""
            total = prop(drive, "Size", 0)
            if mount:
                try:
                    st = os.statvfs(mount)
                    sub = f"{size(st.f_bavail * st.f_frsize)} free of {size(total)}"
                except OSError:
                    sub = size(total)
            else:
                sub = f"{size(total)}, not mounted"
            rows.append({"disk": disk, "name": label or f"{size(total)} drive", "mount": mount, "sub": sub})
        return rows

    def emit(self):
        self.pending = 0
        rows = self.compute()
        if rows != self.last:
            self.last = rows
            print(json.dumps(rows, separators=(",", ":"), ensure_ascii=False), flush=True)
        return False

    def run(self):
        # Quit with the shell instead of idling as an orphan.
        GLib.io_add_watch(sys.stdout.fileno(), GLib.PRIORITY_DEFAULT,
                          GLib.IOCondition.HUP | GLib.IOCondition.ERR, lambda *_: self.loop.quit())
        GLib.timeout_add_seconds(30, lambda: self.schedule() or True)
        self.emit()
        self.loop.run()


if __name__ == "__main__":
    Drives().run()
