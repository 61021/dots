#!/usr/bin/env python3
"""Streams what is watching or recording, for the bar's privacy chip.

One JSON object per change: {"screen": int, "cam": bool, "cam_app": "firefox"}.
`screen` counts Hyprland's screencast events (a window or output is being
shared), the shell's own snapshot included; it starts at 0, since Hyprland has no query for it. `cam` is true
while any process holds a /dev/video* node open: inotify reports the open and
close, /proc says who. The microphone is not here: audio.sh already reports it.
"""

import ctypes
import glob
import json
import os
import select
import socket
import struct
import sys

IN_OPEN, IN_CLOSE, IN_CREATE = 0x20, 0x08 | 0x10, 0x100
# They probe every camera at login and on hotplug without recording.
PROBES = {"wireplumber", "pipewire", "udevadm", "systemd-udevd"}

libc = ctypes.CDLL("libc.so.6", use_errno=True)


def watch_cameras(fd: int, seen: set[str]) -> None:
    for dev in glob.glob("/dev/video*"):
        if dev not in seen and libc.inotify_add_watch(fd, dev.encode(), IN_OPEN | IN_CLOSE) >= 0:
            seen.add(dev)


def camera_user() -> str:
    """Name of a process holding a camera open, or ""."""
    for fd in glob.glob("/proc/[0-9]*/fd/*"):
        try:
            if not os.readlink(fd).startswith("/dev/video"):
                continue
            with open(f"/proc/{fd.split('/')[2]}/comm") as f:
                name = f.read().strip()
        except OSError:
            continue
        if name not in PROBES:
            return name
    return ""


def main() -> None:
    ino = libc.inotify_init1(os.O_NONBLOCK)
    seen: set[str] = set()
    watch_cameras(ino, seen)
    libc.inotify_add_watch(ino, b"/dev", IN_CREATE)

    hypr = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    hypr.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr",
                              os.environ["HYPRLAND_INSTANCE_SIGNATURE"], ".socket2.sock"))

    screen, last, buf = 0, None, b""
    while True:
        app = camera_user()
        state = {"screen": screen, "cam": bool(app), "cam_app": app}
        if state != last:
            last = state
            sys.stdout.write(json.dumps(state, separators=(",", ":")) + "\n")
            sys.stdout.flush()

        ready = select.select([ino, hypr], [], [])[0]
        if hypr in ready:
            data = hypr.recv(4096)
            if not data:
                return  # Hyprland went away
            buf += data
            lines, _, buf = buf.rpartition(b"\n")
            for line in lines.split(b"\n"):
                name, _, payload = line.partition(b">>")
                if name == b"screencast":
                    screen = max(0, screen + (1 if payload.split(b",")[0] == b"1" else -1))
        if ino in ready:
            # Let an open/close burst settle, then drain it.
            select.select([], [], [], 0.3)
            try:
                raw = os.read(ino, 65536)
            except BlockingIOError:
                raw = b""
            pos = 0
            while pos + 16 <= len(raw):
                _, mask, _, length = struct.unpack_from("iIII", raw, pos)
                pos += 16 + length
                if mask & IN_CREATE:
                    watch_cameras(ino, seen)


if __name__ == "__main__":
    main()
