#!/usr/bin/env bash
# DISARMED since 2026-12-15: `up` refuses to run. Read the note at `up` below
# before changing that. What this header says about safety is not enough.
#
# nest.sh up|sync|down: a hidden nested Hyprland running a COPY of this shell,
# for testing it without touching the real session. `source $NEST/env.sh` after
# `up` for the helpers (q, nsend, click, key, NW, NH).
#
# What keeps it away from the real desktop:
#   - HYPRLAND_NO_SD_VARS: the nested instance never rewrites the systemd or
#     D-Bus activation environment.
#   - Every input device it finds at start is switched off. A nested Hyprland
#     opens the machine's real mouse, touchpad and keyboard through the seat,
#     hidden workspace or not, so every move, click and key on the desktop
#     would also land in the copy. Only the virtual pointer and keyboard the
#     tests create afterwards work in it. The window also carries no_focus and
#     is parked at -6000,0.
#     A device plugged in while it runs is not covered; check.sh stops when
#     the copy's pointer moves by itself.
#   - It never runs a terminal: for six minutes on 2026-12-15 one sat in it and
#     ran every line typed on the real keyboard as a command.
#   - Never start it with LIBSEAT_BACKEND=noop to keep devices out: it then
#     opens the real GPU and tries mode sets on it.
#   - The copy's acting scripts are no-ops, the network and Bluetooth listeners
#     are fakes, and every detached command in its QML is turned into a log line.
#   - It runs on a private session bus, so it owns notifications there, not here.
# Still real in the copy: volume, the power profile and media keys of a
# player on the real bus. A test never presses those.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
TOOLS=${XDG_CACHE_HOME:-$HOME/.cache}/kw-shell-test
NEST=${NEST:-${XDG_RUNTIME_DIR:-/tmp}/kw-shell-test}
NW=1404 NH=820

tools() {
  mkdir -p "$TOOLS"
  if [ ! -x "$TOOLS/vptr" ] || [ "$SRC/test/vptr.c" -nt "$TOOLS/vptr" ]; then
    ( cd "$TOOLS" && wayland-scanner client-header "$SRC/test/virtual-pointer.xml" virtual-pointer.h \
        && wayland-scanner private-code "$SRC/test/virtual-pointer.xml" virtual-pointer.c \
        && gcc -O1 -I. -o vptr "$SRC/test/vptr.c" virtual-pointer.c -lwayland-client ) || { echo "could not build vptr" >&2; exit 1; }
  fi
  command -v wtype >/dev/null || [ -x "$TOOLS/wtype" ] || echo "no wtype (put the binary in $TOOLS): key tests will be skipped" >&2
}
# Which Hyprland is which comes from the processes, never from the caller's
# environment (it may be the copy's own, after sourcing env.sh): a nested one
# was started with this helper's config, the real one was not. Only a nested
# one is ever stopped.
RUN=/run/user/$(id -u)/hypr
lockpid() { sed -n 1p "$1/hyprland.lock" 2>/dev/null; }
alive()   { [ -n "$1" ] && kill -0 "$1" 2>/dev/null; }
nested()  { tr '\0' ' ' < "/proc/$1/cmdline" 2>/dev/null | grep -q -- "--config $NEST/nested.lua"; }
REAL_SIG="" NEST_SIG=""
for d in "$RUN"/*/; do
  pid=$(lockpid "$d"); alive "$pid" || continue
  if nested "$pid"; then NEST_SIG=$(basename "$d"); else REAL_SIG=$(basename "$d"); fi
done
[ -n "$REAL_SIG" ] || { echo "no running Hyprland session found" >&2; exit 1; }
REAL_WL=$(systemctl --user show-environment | sed -n 's/^WAYLAND_DISPLAY=//p'); REAL_WL=${REAL_WL:-wayland-1}
REAL_DISPLAY=$(systemctl --user show-environment | sed -n 's/^DISPLAY=//p'); REAL_DISPLAY=${REAL_DISPLAY:-:0}
export HYPRLAND_INSTANCE_SIGNATURE=$REAL_SIG WAYLAND_DISPLAY=$REAL_WL DISPLAY=$REAL_DISPLAY

real_env() { # in case anything did touch it
  DISPLAY=${REAL_DISPLAY:-:0} WAYLAND_DISPLAY=$REAL_WL HYPRLAND_INSTANCE_SIGNATURE=$REAL_SIG \
    dbus-update-activation-environment --systemd DISPLAY WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE
}
stop_copy() {
  local live p
  live=$(systemctl --user show -p MainPID --value kw-shell.service)
  for p in $(pgrep -x quickshell); do [ "$p" != "$live" ] && kill "$p"; done
  sleep 0.4
}
sync_copy() {
  rm -rf "$NEST/full"; cp -r "$SRC" "$NEST/full"; rm -rf "$NEST/full/test"
  cd "$NEST/full/scripts" || exit 1
  for f in wifi.sh bt-send brightness.sh eye-comfort.sh metered.sh tv-mode.sh away-mode.sh drive-eject.sh power-profile.sh vpn.sh kw; do
    [ -e "$f" ] && printf '#!/bin/sh\nexit 0\n' > "$f"
  done
  cat > nm-listen.py <<'F'
#!/bin/sh
I=$HOME/.config/quickshell/icons
echo '{"icon":"'$I'/wifi-high.svg","label":"Home","tip":"Home, 82%","state":"wifi","radio":true,"conn":{"ssid":"Test network","uuid":"u-1","signal":82,"icon":"wifi-high","sec":true,"band":"5 GHz","ip":"192.168.1.20","sub":"5 GHz · 192.168.1.20"},"busy":"","scanning":false,"vpn":{"state":"disconnected","name":""},"metered":{"on":false,"conn":"Home"}}'
echo 'LIST {"known":[{"ssid":"Phone hotspot","saved":true,"sec":true,"eap":false,"uuid":"u-2","uuids":"u-2","icon":"wifi-medium"}],"others":[{"ssid":"Cafe Guest","saved":false,"sec":false,"eap":false,"uuid":"","uuids":"","icon":"wifi-high"},{"ssid":"Neighbour 2.4","saved":false,"sec":true,"eap":false,"uuid":"","uuids":"","icon":"wifi-low"}]}'
exec sleep 100000
F
  cat > bt-listen.py <<'F'
#!/bin/sh
echo '{"on":true,"scanning":false,"busy":"","act":"","err":"","count":0,"summary":"","devs":[]}'
echo 'LIST {"mine":[{"path":"/x/1","name":"Test pad","icon":"game-controller","conn":false,"bat":-1,"sub":"Not connected"}],"nearby":[]}'
exec sleep 100000
F
  cat > vpn-toggle.sh <<'F'
#!/bin/sh
# Stub: `need` asks for nothing; `up` is refused after a second unless the code is 111111.
case "$1" in
  up) read -r code; read -r pass; sleep 1; [ "$code" = 111111 ] && exit 0; echo "Sign-in refused. Check the code; if the password changed, type the new one."; exit 1 ;;
esac
F
  chmod +x ./*
  # Nothing the copy starts detached may run: warp-cli, systemctl, kw-lock,
  # the settings apps, the notification hooks.
  # The session has one polkit agent, and it is the real shell: the copy gets
  # a stand-in that takes "right" and refuses anything else.
  cat > "$NEST/full/services/Auth.qml" <<'A'
pragma Singleton
import QtQuick
import Quickshell
Singleton {
    id: root
    property var flow: null
    property string last: ""
    function ask(): void { last = ""; fake.failed = false; flow = fake; }
    QtObject {
        id: fake
        signal authenticationFailed
        property string message: "Authentication is needed to run a check as the super user"
        property string inputPrompt: "Password: "
        property bool responseVisible: false
        property bool isResponseRequired: true
        property string supplementaryMessage: ""
        property bool supplementaryIsError: false
        property bool failed: false
        function submit(value: string): void {
            root.last = value === "right" ? "accepted" : "refused";
            if (value === "right") root.flow = null;
            else { failed = true; authenticationFailed(); }
        }
        function cancelAuthenticationRequest(): void { root.last = "cancelled"; root.flow = null; }
    }
}
A
  # Apps start through Hyprland; only the launcher check's own entry may.
  sed -i 's|^\( *\)Hyprland\.dispatch(|\1if (!line.includes("kw-shell-test")) console.log("not run:", line); else Hyprland.dispatch(|' "$NEST/full/services/Apps.qml"
  mkdir -p "$NEST/data/applications"
  printf '[Desktop Entry]\nType=Application\nName=Zz Shell Check Probe\nExec=touch %s/launched\nIcon=application-x-executable\n' "$NEST" > "$NEST/data/applications/kw-check-probe.desktop"
  grep -rl 'Quickshell\.execDetached(' "$NEST/full" --include=*.qml | xargs -r sed -i 's/Quickshell\.execDetached(/console.log("not run:", /g'
  # What is open, and a little more, for the checks to read.
  python3 - "$NEST/full/shell.qml" <<'P'
import re, sys
p = sys.argv[1]; s = open(p).read()
s, n = re.subn(r'function state\(\): string \{[^\n]*\}', 'function state(): string { return (Ui.popup || "closed") + (Ui.view !== "" ? " " + Ui.view : "") + " toasts=" + Notifs.toasts.length + " list=" + Notifs.all.length + " dnd=" + (Notifs.paused ? "on" : "off") + " auth=" + (Auth.last || "-") + " run=" + (Apps.results.length > 0 ? Apps.results[0].id : "-") + "/" + Apps.results.length + " ws=" + Hypr.ws.map(w => w.id + ":" + w.icons.length + (w.active ? "*" : "")).join(","); }', s)
assert n == 1, "state() not found in shell.qml"
s, n = re.subn(r'(function close\(\): void \{ Ui\.close\(\); \})', r'\1\n        function auth(): void { Auth.ask(); }', s)
assert n == 1, "close() not found in shell.qml"
open(p, "w").write(s)
P
}
start_copy() {
  cat > "$NEST/run.sh" <<R
#!/bin/sh
[ -S $NEST/bus ] || dbus-daemon --session --address=unix:path=$NEST/bus --fork
export DBUS_SESSION_BUS_ADDRESS=unix:path=$NEST/bus
export XDG_DATA_DIRS=\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:$NEST/data
exec /usr/bin/quickshell -p $NEST/full >$NEST/qs.log 2>&1
R
  chmod +x "$NEST/run.sh"
  ( . "$NEST/env.sh"; hyprctl eval "hl.exec_cmd(\"$NEST/run.sh\")" >/dev/null )
  for _ in $(seq 20); do sleep 0.5; ( . "$NEST/env.sh"; q state 2>/dev/null ) | grep -q . && return 0; done
  echo "the copy did not come up; see $NEST/qs.log" >&2; return 1
}

case "${1:-}" in
  up)
    # A nested Hyprland ends the real session at the next Ctrl+C. The real
    # Hyprland holds the seat through seatd, so nobody holds the login session
    # in logind, and the nested one, refused by seatd, falls back to logind
    # and takes it (that is also how it gets the real input devices). When it
    # exits, logind hands tty1 back in text mode. Every key typed on the
    # desktop then also reaches tty1, and Ctrl+C there is a SIGINT for the
    # session started from it: uwsm stops the session and every app with it.
    # It did, each time within two minutes of a nested run: 2026-12-14 17:42,
    # 2026-12-15 14:49 and 16:14. Switching the devices off does not help.
    # Lift this only with the nested instance kept off logind and that
    # proven: LIBSEAT_BACKEND=seatd is the candidate (libseat then never
    # falls back), not yet run. Proof = the nested instance lists no real
    # input device before anything is switched off.
    echo "nest.sh is disarmed: a nested Hyprland leaves the real session one Ctrl+C from ending (see the note at 'up' in $0)." >&2
    exit 1
    tools; mkdir -p "$NEST"
    printf 'REAL_SIG=%s\nREAL_WL=%s\nREAL_DISPLAY=%s\n' "$REAL_SIG" "$REAL_WL" "$REAL_DISPLAY" > "$NEST/real"
    cat > "$NEST/nested.lua" <<'L'
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.0 })
hl.config({
    general = { gaps_in = 9, gaps_out = 18, border_size = 1, layout = "master" },
    decoration = { rounding = 16, blur = { enabled = true, size = 8, passes = 3 } },
    animations = { enabled = true },
    misc = { force_default_wallpaper = 0, disable_hyprland_logo = true, disable_splash_rendering = true, background_color = "rgb(203040)" },
    ecosystem = { no_donation_nag = true, no_update_news = true },
})
hl.layer_rule({ name = "kw-menu", match = { namespace = "^kw-menu$" }, blur = true, ignore_alpha = 0.75, no_anim = true })
hl.layer_rule({ name = "kw-sheet", match = { namespace = "^kw-sheet$" }, no_anim = true })
hl.layer_rule({ name = "kw-toasts", match = { namespace = "^kw-toasts$" }, no_anim = true })
hl.layer_rule({ name = "kw-auth", match = { namespace = "^kw-auth$" }, blur = true, ignore_alpha = 0.75, no_anim = true })
L
    sync_copy
    # A folder left by an instance that is gone would be taken for the new one.
    for d in "$RUN"/*/; do alive "$(lockpid "$d")" || rm -rf "$d"; done
    hyprctl eval "hl.exec_cmd(\"env HYPRLAND_NO_SD_VARS=1 Hyprland --config $NEST/nested.lua\", { workspace = \"9 silent\", render_unfocused = true, no_focus = true, float = true })" >/dev/null
    sleep 3
    addr=$(hyprctl clients -j | jq -r '.[] | select(.class=="aquamarine") | .address' | head -1)
    [ -n "$addr" ] || { echo "the nested Hyprland did not start" >&2; exit 1; }
    hyprctl dispatch "hl.dsp.window.float({ action = \"enable\", window = \"address:$addr\" })" >/dev/null
    hyprctl dispatch "hl.dsp.window.resize({ x = $NW, y = $NH, window = \"address:$addr\" })" >/dev/null
    hyprctl dispatch "hl.dsp.window.move({ x = -6000, y = 0, window = \"address:$addr\" })" >/dev/null
    sleep 0.6
    at=$(hyprctl clients -j | jq -r '.[] | select(.class=="aquamarine") | "\(.at[0])"')
    [ "$at" = -6000 ] || { echo "the nested window is not off-screen (at $at): stopping" >&2; "$0" down; exit 1; }
    nest=""; for d in "$RUN"/*/; do pid=$(lockpid "$d"); alive "$pid" && nested "$pid" && nest=$(basename "$d"); done
    [ -n "$nest" ] || { echo "the nested Hyprland is not running" >&2; exit 1; }
    printf 'NEST_SIG=%s\n' "$nest" >> "$NEST/real"
    for dev in $(HYPRLAND_INSTANCE_SIGNATURE=$nest hyprctl devices -j | jq -r '[.mice[], .keyboards[], .tablets[]?, .touch[]?] | .[].name'); do
      HYPRLAND_INSTANCE_SIGNATURE=$nest hyprctl eval "hl.device({ name = [[$dev]], enabled = false })" >/dev/null
    done
    wl=$(sed -n 2p "/run/user/1000/hypr/$nest/hyprland.lock")
    cat > "$NEST/env.sh" <<E
export XDG_RUNTIME_DIR=/run/user/1000 HYPRLAND_INSTANCE_SIGNATURE=$nest WAYLAND_DISPLAY=$wl
unset DISPLAY
export PATH=$TOOLS:\$PATH
NEST=$NEST NW=$NW NH=$NH
q() { /usr/bin/qs ipc -p $NEST/full call kw "\$@"; }
nsend() { DBUS_SESSION_BUS_ADDRESS=unix:path=$NEST/bus notify-send "\$@"; }
click() { vptr $NW $NH "\$@"; }
key() { wtype -k "\$1"; }
E
    real_env
    start_copy || exit 1
    echo "$NEST/env.sh"
    ;;
  sync)
    # Stop the copy first: it watches its files and would reload a half-copied tree.
    stop_copy; sync_copy; start_copy
    ;;
  down)
    stop_copy
    [ -n "$NEST_SIG" ] && HYPRLAND_INSTANCE_SIGNATURE=$NEST_SIG hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1
    sleep 1
    # Whatever nested instance is still alive goes too (one came back once after
    # a plain kill). The real one is never a candidate.
    for _ in 1 2 3 4 5 6; do
      left=0
      for d in "$RUN"/*/; do
        pid=$(lockpid "$d")
        if alive "$pid"; then nested "$pid" && { kill "$pid"; left=1; }; else rm -rf "$d"; fi
      done
      [ "$left" = 0 ] && break
      sleep 1
    done
    # A dying instance can write its folder back once more.
    sleep 1.5
    for d in "$RUN"/*/; do alive "$(lockpid "$d")" || rm -rf "$d"; done
    real_env
    ;;
  *) echo "usage: nest.sh up|sync|down" >&2; exit 2 ;;
esac
