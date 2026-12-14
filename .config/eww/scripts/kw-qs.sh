#!/usr/bin/env bash
# Quick settings, the GNOME-style system menu under the bar's status button.
#   kw-qs.sh            toggle (status button, Super+A, ROG key)
#   kw-qs.sh wifi|bt    open on that menu; closes when it is already showing (Super+N, Super+B)
#   kw-qs.sh view X     switch the open menu to X (wifi|bt|profile|eye|power|audio), or fold X
#   kw-qs.sh close
# Opening is open-many plus one update, far under eww's 200ms onclick budget.
# Wi-Fi scans only while its menu shows (SIGUSR1/USR2 to scripts/net/nm-listen.py),
# Bluetooth likewise (open/close to scripts/bt/bt-listen.py, plus the flag file
# for a listener that starts later). Bluetooth toasts are muted while the menu
# is up (dunst rule kw-qs-quiet): the menu already shows the change.
# Open state comes from `hyprctl layers`, never `eww active-windows` (a second
# daemon's surfaces are invisible to the CLI); a surface that survives
# `eww close` belongs to a daemon this CLI can't reach, so the bar relaunches.
set -euo pipefail

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/kw-qs.lock"
flock -n 9 || exit 0

S=~/.config/eww/scripts
PID_FILE="${XDG_RUNTIME_DIR:-/tmp}/kw-net.pid"
BT_FLAG="${XDG_RUNTIME_DIR:-/tmp}/kw-bt.open"

surfaces() { # <namespace regex>
  hyprctl -j layers 2>/dev/null | jq --arg re "$1" '[.. | objects | select((.namespace? // "") | test($re))] | length' 2>/dev/null || echo 0
}
# One hyprctl round trip for the open path: "<kw-qs surfaces> <kw-dm surfaces> <focused monitor>".
state() {
  hyprctl -j --batch 'layers;monitors' 2>/dev/null | jq -s -r '
    def n(re): [.[0] | .. | objects | select((.namespace? // "") | test(re))] | length;
    "\(n("^kw-qs$")) \(n("^kw-dm$")) \([.[1] | to_entries[] | select(.value.focused)][0].key // 0)"' 2>/dev/null || echo "0 0 0"
}
signal_net() { kill "-$1" "$(cat "$PID_FILE" 2>/dev/null)" 2>/dev/null || true; }
upd() { eww update "$@" 9>&- >/dev/null 2>&1 || true; }

enter() {
  case $1 in
    wifi) signal_net USR1 ;;
    bt) touch "$BT_FLAG"; "$S/bt/bt-action.sh" open 9>&- || true ;;
  esac
}
leave() {
  case $1 in
    wifi)
      signal_net USR2
      eww close kw-wifi-pw 9>&- >/dev/null 2>&1 || true
      upd kw-wifi-prompt='' kw-wifi-error='' kw-wifi-forget='' ;;
    bt) rm -f "$BT_FLAG"; "$S/bt/bt-action.sh" close 9>&- || true; upd kw-bt-forget='' ;;
    power) upd power-arm='' ;;
  esac
}
current_view() { eww get qs-view 9>&- 2>/dev/null || true; }

set_view() { # <view>; "" folds the open menu
  local old new=$1
  old=$(current_view)
  [ "$old" = "$new" ] && new=""
  [ -n "$old" ] && leave "$old"
  upd qs-view="$new"
  [ -n "$new" ] && enter "$new"
  return 0
}

close() {
  # The card lifts and fades for 110ms (styles/_qs.scss) before the window goes:
  # a closed surface keeps its last frame, so the motion has to finish first.
  upd qs-anim=out qs-open=false
  local t0; t0=$(date +%s%N)
  dunstctl rule kw-qs-quiet disable >/dev/null 2>&1 || true
  local v; v=$(current_view)
  [ -n "$v" ] && leave "$v"
  local left=$(( 115 - ($(date +%s%N) - t0) / 1000000 ))
  [ "$left" -gt 0 ] && sleep "0.$(printf '%03d' "$left")"
  eww close kw-qs kw-qs-bg kw-wifi-pw 9>&- >/dev/null 2>&1 || true
  upd qs-anim='' qs-view='' power-arm='' kw-bt-forget='' kw-wifi-forget='' \
      kw-wifi-prompt='' kw-wifi-error='' kw-wifi-busy=''
  for _ in $(seq 1 12); do
    [ "$(surfaces '^kw-qs')" -eq 0 ] && return 0
    sleep 0.1
  done
  setsid -f "$S/kw-bar-launch.sh" 9>&- >/dev/null 2>&1
}

open() { # [view]
  local view=${1:-}
  # The date menu fades out while this one drops in.
  [ "$DM_OPEN" -gt 0 ] && { "$S/kw-datemenu.sh" close 9>&- >/dev/null 2>&1 & }
  dunstctl rule kw-qs-quiet enable 9>&- >/dev/null 2>&1 &
  # A menu view must be set before the window builds; the bar's lit state can follow it.
  [ -n "$view" ] && upd qs-open=true qs-view="$view"
  local mon_id=$MON open_err
  # A reply slower than the CLI's 100ms timeout still opens the menu; only an unreachable daemon is a failure.
  open_err=$(eww --no-daemonize open-many --arg "kw-qs-bg:mon=$mon_id" --arg "kw-qs:mon=$mon_id" kw-qs-bg kw-qs 9>&- 2>&1 >/dev/null || true)
  case $open_err in
    *"Failed to connect"*)
      dunstctl rule kw-qs-quiet disable >/dev/null 2>&1 || true
      setsid -f "$S/kw-bar-launch.sh" 9>&- >/dev/null 2>&1
      exit 1 ;;
  esac
  # Only once the window has mapped, so the card has a first frame to drop from.
  if [ -z "$view" ]; then upd qs-anim=in qs-open=true; else upd qs-anim=in; fi
  [ -n "$view" ] && enter "$view"
  return 0
}

is_open() { [ "$QS_OPEN" -gt 0 ]; }

[ "${1:-}" = close ] && { close; exit 0; }
read -r QS_OPEN DM_OPEN MON <<<"$(state)"
case "${1:-}" in
  view) is_open && set_view "${2:-}" ;;
  wifi|bt)
    if ! is_open; then open "$1"
    elif [ "$(current_view)" = "$1" ]; then close
    else set_view "$1"
    fi ;;
  *) if is_open; then close; else open; fi ;;
esac
exit 0
