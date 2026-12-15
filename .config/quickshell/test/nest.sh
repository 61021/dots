#!/usr/bin/env bash
# nest.sh up|sync|down: a hidden nested Hyprland running a COPY of this shell,
# for testing it without touching the real session. `source $NEST/env.sh` after
# `up` for the helpers (q, nsend, click, key, NW, NH).
#
# What keeps it away from the real desktop:
#   - HYPRLAND_NO_SD_VARS: the nested instance never rewrites the systemd or
#     D-Bus activation environment.
#   - Its window floats at -6000,0 on workspace 9. A nested window gets the real
#     pointer wherever it overlaps the screen, hidden workspace or not, so it
#     sits where no pointer can reach.
#   - The copy's acting scripts are no-ops, the network and Bluetooth listeners
#     are fakes, and the notification hooks point at /bin/true.
#   - It runs on a private session bus, so it owns notifications there, not here.
# Still real in the copy: volume, power profile, WARP, the power menu rows and
# tray entries. A test never presses those.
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
  sed -i 's|home + "/.local/bin/kw-notif-sound"|"/bin/true"|; s|home + "/.local/bin/kw-slash"|"/bin/true"|' "$NEST/full/services/Notifs.qml"
  # What is open, and a little more, for the checks to read.
  python3 - "$NEST/full/shell.qml" <<'P'
import re, sys
p = sys.argv[1]; s = open(p).read()
s, n = re.subn(r'function state\(\): string \{[^\n]*\}', 'function state(): string { return (Ui.popup || "closed") + (Ui.view !== "" ? " " + Ui.view : "") + " toasts=" + Notifs.toasts.length + " list=" + Notifs.all.length + " dnd=" + (Notifs.paused ? "on" : "off"); }', s)
assert n == 1, "state() not found in shell.qml"
open(p, "w").write(s)
P
}
start_copy() {
  cat > "$NEST/run.sh" <<R
#!/bin/sh
[ -S $NEST/bus ] || dbus-daemon --session --address=unix:path=$NEST/bus --fork
export DBUS_SESSION_BUS_ADDRESS=unix:path=$NEST/bus
exec /usr/bin/quickshell -p $NEST/full >$NEST/qs.log 2>&1
R
  chmod +x "$NEST/run.sh"
  ( . "$NEST/env.sh"; hyprctl eval "hl.exec_cmd(\"$NEST/run.sh\")" >/dev/null )
  for _ in $(seq 20); do sleep 0.5; ( . "$NEST/env.sh"; q state 2>/dev/null ) | grep -q . && return 0; done
  echo "the copy did not come up; see $NEST/qs.log" >&2; return 1
}

case "${1:-}" in
  up)
    tools; mkdir -p "$NEST"
    REAL_SIG=$HYPRLAND_INSTANCE_SIGNATURE REAL_WL=$WAYLAND_DISPLAY REAL_DISPLAY=${DISPLAY:-:0}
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
L
    sync_copy
    hyprctl eval "hl.exec_cmd(\"env HYPRLAND_NO_SD_VARS=1 Hyprland --config $NEST/nested.lua\", { workspace = \"9 silent\", render_unfocused = true })" >/dev/null
    sleep 3
    addr=$(hyprctl clients -j | jq -r '.[] | select(.class=="aquamarine") | .address' | head -1)
    [ -n "$addr" ] || { echo "the nested Hyprland did not start" >&2; exit 1; }
    hyprctl dispatch "hl.dsp.window.float({ action = \"enable\", window = \"address:$addr\" })" >/dev/null
    hyprctl dispatch "hl.dsp.window.resize({ x = $NW, y = $NH, window = \"address:$addr\" })" >/dev/null
    hyprctl dispatch "hl.dsp.window.move({ x = -6000, y = 0, window = \"address:$addr\" })" >/dev/null
    sleep 0.6
    at=$(hyprctl clients -j | jq -r '.[] | select(.class=="aquamarine") | "\(.at[0])"')
    [ "$at" = -6000 ] || { echo "the nested window is not off-screen (at $at): stopping" >&2; "$0" down; exit 1; }
    nest=""; for d in /run/user/1000/hypr/*/; do s=$(basename "$d"); [ "$s" != "$REAL_SIG" ] && nest=$s; done
    printf 'NEST_SIG=%s\n' "$nest" >> "$NEST/real"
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
    [ -f "$NEST/real" ] && . "$NEST/real"
    stop_copy
    [ -n "${NEST_SIG:-}" ] && kill "$(sed -n 1p "/run/user/1000/hypr/$NEST_SIG/hyprland.lock" 2>/dev/null)" 2>/dev/null
    sleep 1.2
    [ -n "${NEST_SIG:-}" ] && rm -rf "/run/user/1000/hypr/$NEST_SIG"
    [ -n "${REAL_SIG:-}" ] && real_env
    ;;
  *) echo "usage: nest.sh up|sync|down" >&2; exit 2 ;;
esac
