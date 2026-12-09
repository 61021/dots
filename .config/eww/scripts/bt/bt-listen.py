#!/usr/bin/env python3
"""Bluetooth state for the kw-bt panel, straight from BlueZ over D-Bus.

Event-driven: BlueZ's object-manager signals, no polling and no bluetoothctl. The one
exception is a gamepad's battery, which its kernel driver reports and nothing signals
(it also appears a moment after BlueZ says the pad connected): it is re-read once a
minute while a connected device has no BlueZ battery.
The bar's device chips use `bt` too, so this runs as long as the bar does.
Two outputs, like nm-listen.py, so a busy flag or RSSI tick never rebuilds rows:

  stdout (deflisten `bt`)     hot state, one JSON line per real change
  `eww update bt-list=...`    {"mine": [...], "nearby": [...]}, only when rows change

Commands arrive one per line on the FIFO $XDG_RUNTIME_DIR/kw-bt.fifo:
  open | close | rescan | power on|off | connect P | disconnect P | pair P | forget P
(P = BlueZ object path). `open` scans while the panel is up (capped); the
$XDG_RUNTIME_DIR/kw-bt.open flag covers a panel opened before this started.

Pairing runs through this process's own agent (not the default one, so blueman
keeps handling everything else) and only says yes to the device being paired.
"""
import json
import os
import subprocess
import sys

from gi.repository import Gio, GLib

RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
FIFO = os.path.join(RUN, "kw-bt.fifo")
OPEN_FLAG = os.path.join(RUN, "kw-bt.open")
AGENT_PATH = "/kw/bt/agent"
DEBOUNCE_MS = 100
SCAN_CAP_S = 180
ERR_CLEAR_S = 5
NEARBY_MAX = 8
PSU = "/sys/class/power_supply"
BAT_POLL_S = 60
# GameSir pads in DualShock 4 mode send 0 in the report's battery field (5% forever, even on a cable).
NO_BATTERY = {"D0:56:80:64:2F:53", "D0:56:80:B8:FB:EA"}

ICONS = {
    "input-gaming": ("game-controller", "Game controller"),
    "audio-headset": ("headphones", "Headset"),
    "audio-headphones": ("headphones", "Headphones"),
    "audio-card": ("speaker-hifi", "Speaker"),
    "input-keyboard": ("keyboard", "Keyboard"),
    "input-mouse": ("mouse", "Mouse"),
    "phone": ("device-mobile", "Phone"),
    "computer": ("laptop", "Computer"),
    "video-display": ("monitor", "Display"),
}

AGENT_XML = """
<node><interface name="org.bluez.Agent1">
  <method name="Release"/>
  <method name="RequestPinCode"><arg type="o" direction="in"/><arg type="s" direction="out"/></method>
  <method name="DisplayPinCode"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
  <method name="RequestPasskey"><arg type="o" direction="in"/><arg type="u" direction="out"/></method>
  <method name="DisplayPasskey"><arg type="o" direction="in"/><arg type="u" direction="in"/><arg type="q" direction="in"/></method>
  <method name="RequestConfirmation"><arg type="o" direction="in"/><arg type="u" direction="in"/></method>
  <method name="RequestAuthorization"><arg type="o" direction="in"/></method>
  <method name="AuthorizeService"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
  <method name="Cancel"/>
</interface></node>
"""


def kernel_battery(address):
    """Charge of a pad whose driver (hid-playstation, hid-nintendo, hid-sony) names its battery after the address."""
    addr = address.lower()
    for name in os.listdir(PSU) if addr else []:
        if addr in name:
            try:
                with open(os.path.join(PSU, name, "capacity")) as f:
                    return int(f.read())
            except (OSError, ValueError):
                return None
    return None


def nearness(rssi):
    """RSSI bucket: rows sort strongest first without reshuffling on every tick."""
    if rssi is None:
        return 3
    return 0 if rssi >= -60 else 1 if rssi >= -75 else 2


class BtWatch:
    def __init__(self):
        self.loop = GLib.MainLoop()
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
        self.manager = Gio.DBusObjectManagerClient.new_for_bus_sync(
            Gio.BusType.SYSTEM, Gio.DBusObjectManagerClientFlags.NONE, "org.bluez", "/", None, None, None
        )
        for sig in ("object-added", "object-removed", "interface-added", "interface-removed",
                    "interface-proxy-properties-changed"):
            self.manager.connect(sig, lambda *_: self.schedule())
        self.panel_open = os.path.exists(OPEN_FLAG)
        self.scanning = False
        self.scan_cap = None
        self.capped = False
        self.busy, self.act, self.err = "", "", ""
        self.err_timer = None
        self.pairing = ""
        self.pending = None
        self.kernel_bat = False
        self.bat_tick = None
        self.last_hot = self.last_list = None
        self.register_agent()
        self.open_fifo()

    # --- BlueZ helpers ----------------------------------------------------------

    def adapter(self):
        for obj in self.manager.get_objects():
            proxy = obj.get_interface("org.bluez.Adapter1")
            if proxy is not None:
                return proxy
        return None

    def prop(self, proxy, name, default=None):
        value = proxy.get_cached_property(name) if proxy else None
        return value.unpack() if value is not None else default

    def device(self, path):
        obj = self.manager.get_object(path)
        return obj.get_interface("org.bluez.Device1") if obj else None

    def name_of(self, path):
        return self.prop(self.device(path), "Alias", "the device")

    def set_prop(self, path, iface, name, value, done=None):
        self.bus.call("org.bluez", path, "org.freedesktop.DBus.Properties", "Set",
                      GLib.Variant("(ssv)", (iface, name, value)), None,
                      Gio.DBusCallFlags.NONE, 10000, None, done)

    def call(self, proxy, method, args, on_ok, on_err, timeout_ms=30000):
        def done(p, res):
            try:
                p.call_finish(res)
            except GLib.Error as e:
                on_err(e)
                return
            on_ok()
        proxy.call(method, args, Gio.DBusCallFlags.NONE, timeout_ms, None, done)

    # --- agent: says yes only to the device this panel is pairing ----------------

    def register_agent(self):
        info = Gio.DBusNodeInfo.new_for_xml(AGENT_XML).interfaces[0]
        self.bus.register_object(AGENT_PATH, info, self.on_agent_call, None, None)
        try:
            self.bus.call_sync("org.bluez", "/org/bluez", "org.bluez.AgentManager1", "RegisterAgent",
                               GLib.Variant("(os)", (AGENT_PATH, "NoInputNoOutput")), None,
                               Gio.DBusCallFlags.NONE, 5000, None)
        except GLib.Error:
            pass  # bluetoothd not up yet; Just Works pairing still succeeds without our agent

    def on_agent_call(self, _conn, _sender, _path, _iface, method, params, invocation):
        target = params.unpack()[0] if params.n_children() else ""
        if method in ("RequestConfirmation", "RequestAuthorization", "AuthorizeService") and target == self.pairing:
            invocation.return_value(None)
        elif method in ("Release", "Cancel", "DisplayPinCode", "DisplayPasskey"):
            invocation.return_value(None)
        else:
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Not pairing this device")

    # --- commands from the panel -------------------------------------------------

    def open_fifo(self):
        if not os.path.exists(FIFO):
            os.mkfifo(FIFO, 0o600)
        # O_RDWR keeps a writer open ourselves, so the pipe never hits EOF between commands.
        fd = os.open(FIFO, os.O_RDWR | os.O_NONBLOCK)
        self.fifo_buf = b""
        GLib.io_add_watch(fd, GLib.PRIORITY_DEFAULT, GLib.IOCondition.IN, self.on_fifo)

    def on_fifo(self, fd, _cond):
        try:
            self.fifo_buf += os.read(fd, 4096)
        except BlockingIOError:
            return True
        *lines, self.fifo_buf = self.fifo_buf.split(b"\n")
        for line in lines:
            cmd, _, arg = line.decode(errors="replace").strip().partition(" ")
            handler = getattr(self, f"cmd_{cmd}", None)
            if handler:
                handler(arg.strip())
        return True

    def cmd_open(self, _):
        self.panel_open, self.capped = True, False
        self.start_scan()

    def cmd_close(self, _):
        self.panel_open = False
        self.stop_scan()
        self.schedule()

    def cmd_rescan(self, _):
        self.capped = False
        self.stop_scan()
        self.start_scan()

    def cmd_power(self, state):
        if state == "off":
            subprocess.run(["rfkill", "block", "bluetooth"], check=False)
            return
        subprocess.run(["rfkill", "unblock", "bluetooth"], check=False)
        self.power_tries = 10
        GLib.timeout_add(300, self.power_on_tick)

    def power_on_tick(self):
        adapter = self.adapter()
        if adapter is not None:
            if not self.prop(adapter, "Powered", False):
                self.set_prop(adapter.get_object_path(), "org.bluez.Adapter1", "Powered", GLib.Variant("b", True))
            return False
        self.power_tries -= 1
        return self.power_tries > 0

    def begin(self, path, act):
        self.busy, self.act = path, act
        self.schedule()

    def end(self):
        self.busy = self.act = self.pairing = ""
        self.schedule()

    def fail(self, text):
        self.end()
        self.err = text
        if self.err_timer:
            GLib.source_remove(self.err_timer)
        self.err_timer = GLib.timeout_add_seconds(ERR_CLEAR_S, self.clear_err)
        self.schedule()

    def clear_err(self):
        self.err, self.err_timer = "", None
        self.schedule()
        return False

    def cmd_connect(self, path):
        dev = self.device(path)
        if dev is None:
            return
        name = self.name_of(path)
        self.begin(path, "Connecting…")
        self.call(dev, "Connect", None, self.end,
                  lambda e: self.fail(f"Couldn't connect to {name}. Is it on and in range?"))

    def cmd_disconnect(self, path):
        dev = self.device(path)
        if dev is None:
            return
        self.begin(path, "Disconnecting…")
        self.call(dev, "Disconnect", None, self.end, lambda e: self.fail(f"Couldn't disconnect {self.name_of(path)}"))

    def cmd_pair(self, path):
        dev = self.device(path)
        if dev is None:
            return
        name = self.name_of(path)
        self.pairing = path
        self.begin(path, "Pairing…")

        def paired():
            # Trusted lets it reconnect by itself next time; then connect now.
            self.set_prop(path, "org.bluez.Device1", "Trusted", GLib.Variant("b", True))
            self.pairing = ""
            self.begin(path, "Connecting…")
            self.call(dev, "Connect", None, self.end,
                      lambda e: self.fail(f"Paired {name}, but it didn't connect. Click it to try again."))

        def failed(e):
            if "AlreadyExists" in str(e):
                paired()
            else:
                self.fail(f"Couldn't pair {name}. Put it in pairing mode and try again.")

        self.call(dev, "Pair", None, paired, failed, timeout_ms=60000)

    def cmd_forget(self, path):
        adapter = self.adapter()
        if adapter is None:
            return
        name = self.name_of(path)
        self.call(adapter, "RemoveDevice", GLib.Variant("(o)", (path,)), self.schedule,
                  lambda e: self.fail(f"Couldn't forget {name}"))

    # --- discovery --------------------------------------------------------------

    def start_scan(self):
        adapter = self.adapter()
        if adapter is None or not self.prop(adapter, "Powered", False) or self.scanning:
            self.schedule()
            return
        self.scanning = True
        self.call(adapter, "StartDiscovery", None, self.schedule, lambda e: None)
        self.scan_cap = GLib.timeout_add_seconds(SCAN_CAP_S, self.on_scan_cap)
        self.schedule()

    def stop_scan(self):
        if self.scan_cap:
            GLib.source_remove(self.scan_cap)
            self.scan_cap = None
        if self.scanning:
            self.scanning = False
            adapter = self.adapter()
            if adapter is not None:
                self.call(adapter, "StopDiscovery", None, lambda: None, lambda e: None)

    def on_scan_cap(self):
        self.scan_cap, self.capped = None, True
        self.stop_scan()
        self.schedule()
        return False

    # --- output -----------------------------------------------------------------

    def schedule(self, *_):
        if self.pending is None:
            self.pending = GLib.timeout_add(DEBOUNCE_MS, self.flush)

    def flush(self):
        self.pending = None
        hot, rows = self.compute()
        if hot["on"] and self.panel_open and not self.scanning and not self.capped:
            self.start_scan()  # adapter came up (or back) while the panel is open
            hot, rows = self.compute()
        if self.kernel_bat and self.bat_tick is None:
            self.bat_tick = GLib.timeout_add_seconds(BAT_POLL_S, self.on_bat_tick)
        if hot != self.last_hot:
            self.last_hot = hot
            print(json.dumps(hot, separators=(",", ":"), ensure_ascii=False), flush=True)
        if rows != self.last_list:
            self.last_list = rows
            subprocess.Popen(["eww", "update", "bt-list=" + json.dumps(rows, separators=(",", ":"), ensure_ascii=False)],
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return False

    def on_bat_tick(self):
        if not self.kernel_bat:
            self.bat_tick = None
            return False
        self.schedule()
        return True

    def compute(self):
        adapter = self.adapter()
        on = bool(adapter is not None and self.prop(adapter, "Powered", False))
        if not on and self.scanning:
            self.stop_scan()
        mine, nearby = [], []
        self.kernel_bat = False
        for obj in self.manager.get_objects() if on else []:
            dev = obj.get_interface("org.bluez.Device1")
            if dev is None:
                continue
            icon, kind = ICONS.get(self.prop(dev, "Icon", ""), ("bluetooth", "Device"))
            connected = bool(self.prop(dev, "Connected", False))
            battery = self.prop(obj.get_interface("org.bluez.Battery1"), "Percentage")
            address = self.prop(dev, "Address", "")
            if battery is None and connected and address not in NO_BATTERY:
                battery = kernel_battery(address)
                self.kernel_bat = True
            row = {
                "path": obj.get_object_path(),
                "name": self.prop(dev, "Alias", "") or self.prop(dev, "Address", ""),
                "icon": icon,
                "conn": connected,
                "bat": battery if battery is not None else -1,
            }
            if self.prop(dev, "Paired", False):
                row["sub"] = "Connected" if connected else "Not connected"
                mine.append(row)
            elif self.prop(dev, "Name") and self.panel_open:
                # Unnamed advertisers (beacons, TVs' LE noise) are just clutter.
                row["sub"] = kind
                rssi = self.prop(dev, "RSSI")
                row["near"] = (nearness(rssi), -(rssi if rssi is not None else -999))
                nearby.append(row)
        mine.sort(key=lambda r: (not r["conn"], r["name"].casefold()))
        nearby.sort(key=lambda r: (r["near"][0], r["name"].casefold(), r["near"][1]))
        # BLE beacons rotate addresses under one name; show each name once, its strongest.
        seen = set()
        nearby = [r for r in nearby if not (r["name"] in seen or seen.add(r["name"]))]
        for r in nearby:
            del r["near"]
        connected = [r for r in mine if r["conn"]]
        # Every connected device gets a bar chip; battery tint follows the laptop's (bar/battery.sh).
        devs = [{"name": r["name"], "icon": r["icon"], "bat": r["bat"],
                 "state": "critical" if 0 <= r["bat"] <= 10 else "low" if 0 <= r["bat"] <= 25 else ""}
                for r in connected]
        hot = {
            "on": on,
            "scanning": bool(self.scanning and on),
            "busy": self.busy,
            "act": self.act,
            "err": self.err,
            "count": len(connected),
            "summary": connected[0]["name"] if len(connected) == 1 else f"{len(connected)} devices" if connected else "",
            "devs": devs,
        }
        return hot, {"mine": mine, "nearby": nearby[:NEARBY_MAX]}

    def run(self):
        # The bar keeps this listener alive; quit with eww instead of idling as an orphan.
        GLib.io_add_watch(sys.stdout.fileno(), GLib.PRIORITY_DEFAULT,
                          GLib.IOCondition.HUP | GLib.IOCondition.ERR, lambda *_: self.loop.quit())
        if self.panel_open:
            self.start_scan()
        self.flush()
        try:
            self.loop.run()
        finally:
            self.stop_scan()


if __name__ == "__main__":
    BtWatch().run()
