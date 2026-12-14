#!/usr/bin/env python3
"""Streams Hyprland workspace state as JSON for the bar's `deflisten`.

One compact object per line, e.g.:
  {"ws": [{"id": 2, "monitor": "DP-1", "active": true, "urgent": false,
           "icons": ["/usr/share/.../kitty.svg", ...]}, ...],
   "hl": {"DP-1": {"x": 41, "w": 53, "next": 4}}}

`hl` is where each monitor's sliding highlight sits over its row of pills, in
px from the row's start. GTK gives eww no allocations, so the widths are
computed here and must match .bar-ws-btn in styles/_bar.scss. `next` is the
workspace the row's trailing "new workspace" pill opens: the first free one
after the monitor's last pill (else the lowest free one), among the workspaces
bound to that monitor; 0 while the monitor already shows an empty workspace.

Only occupied workspaces (plus each monitor's visible one) are included;
each window contributes one resolved app-icon path, so icon count ==
window count. `active` means visible on its own monitor (each bar
highlights its own). Special workspaces (negative ids) are excluded.
"""

import configparser
import glob
import json
import os
import select
import socket
import sys

import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk  # noqa: E402

RUNTIME = os.path.join(
    os.environ["XDG_RUNTIME_DIR"], "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"]
)
FALLBACK_ICON = "application-x-executable"
# .bar-ws-btn: 8px padding each side, content min-width 22px; icons 16px, 5px
# apart; pills 3px apart.
PILL_PAD, PILL_MIN, ICON, ICON_GAP, PILL_GAP = 16, 22, 16, 5, 3
RELEVANT = (
    "workspace",
    "createworkspace",
    "destroyworkspace",
    "moveworkspace",
    "renameworkspace",
    "openwindow",
    "closewindow",
    "movewindow",
    "focusedmon",
)

icon_theme = Gtk.IconTheme.get_default()
_icon_cache: dict[str, str] = {}
_desktop_index: dict[str, str] | None = None  # lowercase key -> Icon= value
_urgent_addrs: set[str] = set()  # hex window addresses (no 0x) awaiting attention


def hypr_request(cmd: str) -> object:
    """One-shot JSON request over Hyprland's command socket."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(os.path.join(RUNTIME, ".socket.sock"))
        s.sendall(cmd.encode())
        chunks = []
        while data := s.recv(65536):
            chunks.append(data)
    return json.loads(b"".join(chunks))


def desktop_index() -> dict[str, str]:
    """Map desktop-file basenames and StartupWMClass values to icon names."""
    global _desktop_index
    if _desktop_index is not None:
        return _desktop_index
    index: dict[str, str] = {}
    data_dirs = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")
    data_dirs.insert(0, os.path.expanduser("~/.local/share"))
    for d in data_dirs:
        for path in glob.glob(os.path.join(d, "applications", "*.desktop")):
            cp = configparser.RawConfigParser(interpolation=None, strict=False)
            try:
                cp.read(path, encoding="utf-8")
                entry = cp["Desktop Entry"]
            except Exception:
                continue
            icon = entry.get("Icon")
            if not icon:
                continue
            basename = os.path.basename(path)[: -len(".desktop")].lower()
            index.setdefault(basename, icon)
            wm_class = entry.get("StartupWMClass")
            if wm_class:
                index.setdefault(wm_class.lower(), icon)
    _desktop_index = index
    return index


def resolve_icon(cls: str) -> str:
    """Resolve a window class to an icon file path (cached)."""
    if cls in _icon_cache:
        return _icon_cache[cls]

    candidates = []
    from_desktop = desktop_index().get(cls.lower())
    if from_desktop:
        candidates.append(from_desktop)
    candidates += [cls, cls.lower(), FALLBACK_ICON]

    path = ""
    for name in candidates:
        if os.path.isabs(name) and os.path.isfile(name):
            path = name
            break
        info = icon_theme.lookup_icon(name, 32, 0)
        if info:
            path = info.get_filename()
            break

    _icon_cache[cls] = path
    return path


def emit() -> None:
    workspaces = [w for w in hypr_request("j/workspaces") if w["id"] > 0]
    visible_ids = {
        m["activeWorkspace"]["id"]
        for m in hypr_request("j/monitors")
        if not m.get("disabled")
    }

    icons_by_ws: dict[int, list[str]] = {}
    urgent_ws: set[int] = set()
    live_addrs: set[str] = set()
    clients = hypr_request("j/clients")
    for client in clients:
        ws_id = client["workspace"]["id"]
        addr = client.get("address", "").removeprefix("0x")
        live_addrs.add(addr)
        if ws_id <= 0 or not client.get("mapped", True):
            continue
        cls = client.get("class") or client.get("initialClass") or ""
        icons_by_ws.setdefault(ws_id, []).append(resolve_icon(cls))
        if addr in _urgent_addrs:
            urgent_ws.add(ws_id)

    # Urgency is resolved by the workspace becoming visible (or the
    # window dying).
    _urgent_addrs.intersection_update(live_addrs)
    for client in clients:
        if client["workspace"]["id"] in visible_ids:
            _urgent_addrs.discard(client.get("address", "").removeprefix("0x"))
    urgent_ws.difference_update(visible_ids)

    out = [
        {
            "id": w["id"],
            "monitor": w.get("monitor", ""),
            "active": w["id"] in visible_ids,
            "urgent": w["id"] in urgent_ws,
            "icons": sorted(icons_by_ws.get(w["id"], [])),
        }
        for w in sorted(workspaces, key=lambda w: w["id"])
        if w["id"] in visible_ids or icons_by_ws.get(w["id"])
    ]
    hl: dict[str, dict[str, int]] = {}
    offset: dict[str, int] = {}
    for w in out:
        n = len(w["icons"])
        width = PILL_PAD + max(PILL_MIN, n * ICON + max(n - 1, 0) * ICON_GAP)
        x = offset.get(w["monitor"], 0)
        if w["active"]:
            hl[w["monitor"]] = {"x": x, "w": width}
        offset[w["monitor"]] = x + width + PILL_GAP
    bound: dict[str, list[int]] = {}
    for rule in hypr_request("j/workspacerules"):
        if rule.get("workspaceString", "").isdigit() and rule.get("monitor"):
            bound.setdefault(rule["monitor"], []).append(int(rule["workspaceString"]))
    listed = {w["id"] for w in out}
    for monitor, spot in hl.items():
        mine = [w for w in out if w["monitor"] == monitor]
        free = [i for i in sorted(bound.get(monitor) or range(1, 11)) if i not in listed]
        after = [i for i in free if i > mine[-1]["id"]]
        on_empty = any(w["active"] and not w["icons"] for w in mine)
        spot["next"] = 0 if on_empty or not free else (after or free)[0]
    sys.stdout.write(json.dumps({"ws": out, "hl": hl}, separators=(",", ":")) + "\n")
    sys.stdout.flush()


def process(lines: bytes) -> bool:
    """Digest raw event lines; return whether a re-emit is warranted."""
    dirty = False
    for line in lines.split(b"\n"):
        name, _, payload = line.partition(b">>")
        event = name.decode(errors="replace").removesuffix("v2")
        if event == "urgent":
            _urgent_addrs.add(payload.decode(errors="replace").strip().removeprefix("0x"))
            dirty = True
        elif event in RELEVANT:
            dirty = True
    return dirty


def main() -> None:
    emit()
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(os.path.join(RUNTIME, ".socket2.sock"))
        buf = b""
        while True:
            data = s.recv(4096)
            if not data:
                return  # Hyprland went away
            buf += data
            lines, _, buf = buf.rpartition(b"\n")
            if not process(lines):
                continue
            # Coalesce event bursts into a single fresh emit, still
            # digesting every drained line (urgent events matter).
            while select.select([s], [], [], 0.05)[0]:
                data = s.recv(4096)
                if not data:
                    return
                buf += data
                lines, _, buf = buf.rpartition(b"\n")
                process(lines)
            emit()


if __name__ == "__main__":
    main()
