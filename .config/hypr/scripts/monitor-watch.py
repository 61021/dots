#!/usr/bin/env python3
"""Re-apply the monitor profile whenever Hyprland adds/removes a monitor or reloads its config."""
import json
import os
import socket
import subprocess
import sys
import time
from pathlib import Path

SCRIPT = Path.home() / ".config/hypr/scripts/apply-monitor-profile.sh"
MODE_SCRIPT = SCRIPT.with_name("display-mode.sh")
TV_SCRIPT = SCRIPT.with_name("tv-recover.sh")
EVENTS = {"monitoradded", "monitorremoved", "monitoraddedv2", "monitorremovedv2"}

applied_set = None


def log(msg):
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def monitor_set():
    """Sorted connected-output names (disabled ones included), or None if hyprctl is unavailable."""
    try:
        out = subprocess.run(
            ["hyprctl", "-j", "monitors", "all"], capture_output=True, text=True, timeout=5
        ).stdout
        return ",".join(sorted(m["name"] for m in json.loads(out)))
    except Exception:
        return None


def settle(quiet=2.0, poll=0.5, timeout=20.0):
    """Block until the monitor set has been unchanged for `quiet` seconds.

    Docks bring monitors up one at a time; applying (and relaunching the
    bar) mid-shuffle leaves eww with a wedged invisible surface.
    """
    last = monitor_set()
    stable_since = time.monotonic()
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        time.sleep(poll)
        cur = monitor_set()
        if cur != last:
            last = cur
            stable_since = time.monotonic()
        elif time.monotonic() - stable_since >= quiet:
            return
    log(f"settle timed out after {timeout}s; applying anyway")


def apply():
    global applied_set
    applied_set = monitor_set()
    log(f"applying monitor profile for {applied_set}")
    try:
        # A jammed NVIDIA output blocks the bar's grim check forever; don't let it stop the watcher.
        r = subprocess.run([str(SCRIPT)], capture_output=True, text=True, timeout=90)
    except subprocess.TimeoutExpired:
        log("apply timed out after 90s")
        return
    if r.returncode != 0:
        log(f"apply failed (exit {r.returncode}): {r.stderr.strip()}")
    elif r.stderr.strip():
        log(f"apply stderr: {r.stderr.strip()}")


def recover_tv():
    try:
        r = subprocess.run([str(TV_SCRIPT)], capture_output=True, text=True, timeout=240)
    except subprocess.TimeoutExpired:
        log("tv-recover timed out")
        return
    for line in (r.stdout + r.stderr).strip().splitlines():
        log(line)


def reapply(sig, runtime):
    try:
        mode = Path(f"{runtime}/hypr/{sig}/kw-display-mode").read_text().strip()
    except OSError:
        mode = "extend"
    if mode in ("mirror", "external", "laptop"):
        log(f"config reloaded; restoring display mode {mode}")
        subprocess.run([str(MODE_SCRIPT), mode], capture_output=True, text=True)
    else:
        log("config reloaded; re-applying the profile")
        apply()


def main():
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    if not sig or not runtime:
        sys.exit("HYPRLAND_INSTANCE_SIGNATURE / XDG_RUNTIME_DIR not set")

    sock_path = f"{runtime}/hypr/{sig}/.socket2.sock"

    # Listen first: a screen plugged in during the initial apply would otherwise go unseen.
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(sock_path)
    apply()  # initial layout
    recover_tv()

    buf = b""
    while True:
        chunk = s.recv(65536)
        if not chunk:
            break
        buf += chunk
        *lines, buf = buf.split(b"\n")
        # Events queued while we were busy arrive in one read: act once per batch, not once per
        # event, or a mode switch's three events and a reload queue up ~15 s of settling.
        events = {line.decode("utf-8", "replace").split(">>", 1)[0] for line in lines}
        if "configreloaded" in events:
            # A reload drops every rule set through `hyprctl eval`: mirror and single-screen
            # modes revert, and with two externals the laptop panel comes back on.
            settle(quiet=0.5)
            reapply(sig, runtime)
        if events & EVENTS:
            # Our own apply disables/enables eDP-1 and fires these too; the
            # connected set only changes on a real hotplug, so compare that.
            settle()
            while monitor_set() != applied_set:
                log(f"hotplug: set changed {applied_set} -> {monitor_set()}")
                apply()
                settle()
                recover_tv()

if __name__ == "__main__":
    main()
