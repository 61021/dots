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
GAME_EVENTS = {"openwindow", "movewindowv2", "activewindowv2"}

applied_set = None
applied_ext = []  # descriptions of the externals at the last apply
wanted = None  # (mode, description): a single-screen mode lost with its screen, to restore on return
game_ws = {}  # game window address -> its workspace id while on an external screen


def log(msg):
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def monitors():
    try:
        out = subprocess.run(
            ["hyprctl", "-j", "monitors", "all"], capture_output=True, text=True, timeout=5
        ).stdout
        return json.loads(out)
    except Exception:
        return []


def externals():
    return [m["description"] for m in monitors() if m["name"] != "eDP-1"]


def remember_mode(sig, runtime):
    """When the only external screen vanishes in mirror or external-only mode (a power cut takes
    the TV), keep that mode so it comes back with the screen instead of falling to extend."""
    global wanted
    try:
        mode = Path(f"{runtime}/hypr/{sig}/kw-display-mode").read_text().strip()
    except OSError:
        return
    if mode in ("mirror", "external") and len(applied_ext) == 1 and applied_ext[0] not in externals():
        wanted = (mode, applied_ext[0])
        log(f"remembering display mode {mode} for {applied_ext[0]}")


def restore_mode():
    global wanted
    if not wanted:
        return
    ext = externals()
    if ext == [wanted[1]]:
        log(f"{wanted[1]} is back; restoring display mode {wanted[0]}")
        subprocess.run([str(MODE_SCRIPT), wanted[0]], capture_output=True, text=True, timeout=120)
        wanted = None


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

    Docks bring monitors up one at a time; applying mid-shuffle would lay
    out a set that is about to change.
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
    global applied_set, applied_ext
    applied_set = monitor_set()
    applied_ext = externals()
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


def refit_games():
    """A game keeps the size of the screen it last saw: after a power cut moves it to the laptop panel and back,
    it draws laptop-sized in a corner of the TV (The Witcher 3, 2026-12-20). Fullscreen off and on again makes
    it take the screen it's on now."""
    try:
        clients = json.loads(subprocess.run(["hyprctl", "-j", "clients"], capture_output=True, text=True, timeout=5).stdout)
    except (subprocess.TimeoutExpired, json.JSONDecodeError):
        return
    for c in clients:
        if not c.get("class", "").startswith("steam_app_") or not c.get("fullscreen"):
            continue
        log(f"refitting {c.get('title')} to its screen")
        # Back to the same states: RDR2 runs windowed with client 0 (the game isn't told) to draw 4096x2160.
        for internal, client in ((0, 0), (c["fullscreen"], c.get("fullscreenClient", 0))):
            subprocess.run(["hyprctl", "eval", f"hl.dispatch(hl.dsp.window.fullscreen_state({{ internal = {internal}, client = {client}, window = 'address:{c['address']}' }}))"],
                           capture_output=True, timeout=5)
            time.sleep(2)


def game_clients():
    try:
        clients = json.loads(subprocess.run(["hyprctl", "-j", "clients"], capture_output=True, text=True, timeout=5).stdout)
    except (subprocess.TimeoutExpired, json.JSONDecodeError):
        return []
    return [c for c in clients if c.get("class", "").startswith("steam_app_")]


def remember_games():
    """Only while a game sits on an external screen: during a power cut it lands on the laptop
    panel, and that spot must not overwrite the one to go back to."""
    names = {m["id"]: m["name"] for m in monitors()}
    for c in game_clients():
        if names.get(c.get("monitor")) not in (None, "eDP-1", "FALLBACK") and c["workspace"]["id"] > 0:
            game_ws[c["address"]] = c["workspace"]["id"]


def return_games():
    """A power cut parks a running game on a new workspace (The Witcher 3 came back on 12, 2026-12-21)."""
    games = game_clients()
    alive = {c["address"] for c in games}
    for addr in list(game_ws):
        if addr not in alive:
            del game_ws[addr]
    for c in games:
        want = game_ws.get(c["address"])
        if not want or c["workspace"]["id"] == want:
            continue
        log(f"returning {c.get('title')} to workspace {want}")
        for d in (f"hl.dsp.window.move({{ workspace = {want}, window = 'address:{c['address']}' }})",
                  f"hl.dsp.focus({{ workspace = {want} }})"):
            subprocess.run(["hyprctl", "eval", f"hl.dispatch({d})"], capture_output=True, timeout=5)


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
    # Initial layout; a restart of this watcher keeps a mode set with Super+P instead of resetting it.
    global applied_set, applied_ext
    reapply(sig, runtime)
    applied_set, applied_ext = monitor_set(), externals()
    recover_tv()
    remember_games()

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
                remember_mode(sig, runtime)
                apply()
                settle()
                recover_tv()
                restore_mode()
                return_games()
                refit_games()
        elif events & GAME_EVENTS and monitor_set() == applied_set:
            remember_games()

if __name__ == "__main__":
    main()
