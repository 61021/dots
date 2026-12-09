#!/usr/bin/env bash
# Date menu, the GNOME-style card under the bar's clock: notifications, media
# and the calendar. `kw-datemenu.sh` toggles (clock, Super+C), `close` closes.
# While it is open, toasts land in its list instead of popping over it (dunst
# rule kw-dm-quiet; critical ones still show). Same open/close hardening as kw-qs.sh.
set -euo pipefail

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/kw-datemenu.lock"
flock -n 9 || exit 0

S=~/.config/eww/scripts

surfaces() { # <namespace regex>
  hyprctl -j layers 2>/dev/null | jq --arg re "$1" '[.. | objects | select((.namespace? // "") | test($re))] | length' 2>/dev/null || echo 0
}

# One hyprctl round trip: "<kw-dm surfaces> <kw-qs surfaces> <focused monitor>".
read -r DM_OPEN QS_OPEN MON <<<"$(
  [ "${1:-}" = close ] && echo "1 0 0" || hyprctl -j --batch 'layers;monitors' 2>/dev/null | jq -s -r '
    def n(re): [.[0] | .. | objects | select((.namespace? // "") | test(re))] | length;
    "\(n("^kw-dm$")) \(n("^kw-qs$")) \([.[1] | to_entries[] | select(.value.focused)][0].key // 0)"' 2>/dev/null || echo "0 0 0")"

if [ "$DM_OPEN" -gt 0 ]; then
  # Lift and fade first (styles/_datemenu.scss, 110ms): a closed surface keeps its last frame.
  eww update dm-anim=out dm-open=false 9>&- >/dev/null 2>&1 || true
  dunstctl rule kw-dm-quiet disable >/dev/null 2>&1 || true
  sleep 0.09
  eww close kw-dm kw-dm-bg 9>&- >/dev/null 2>&1 || true
  eww update dm-anim='' 9>&- >/dev/null 2>&1 || true
  for _ in $(seq 1 12); do
    [ "$(surfaces '^kw-dm')" -eq 0 ] && exit 0
    sleep 0.1
  done
  setsid -f "$S/kw-bar-launch.sh" 9>&- >/dev/null 2>&1
  exit 0
fi

# Quick settings fades out while this one drops in.
[ "$QS_OPEN" -gt 0 ] && { "$S/kw-qs.sh" close 9>&- >/dev/null 2>&1 & }
dunstctl rule kw-dm-quiet enable >/dev/null 2>&1 || true
# Fresh month (back to today), list and switch state before the first frame,
# gathered in parallel; the polls take over after.
rm -f "${XDG_RUNTIME_DIR:-/tmp}/kw-calendar.offset"
tmp=$(mktemp -d)
"$S/bar/calendar-data.py" print >"$tmp/cal" 9>&- 2>/dev/null &
"$S/kw-notif-history.sh" 12 >"$tmp/notif" 9>&- 2>/dev/null &
"$S/kw-state.sh" dnd >"$tmp/dnd" 9>&- 2>/dev/null &
mon_id=$MON
wait
cal=$(<"$tmp/cal") notif=$(<"$tmp/notif") dnd=$(<"$tmp/dnd")
rm -rf "$tmp"
args=(dm-open=true "notif-hist=${notif:-[]}")
[ -n "$cal" ] && args+=("kw-cal=$cal")
[ -n "$dnd" ] && args+=("dnd-state=$dnd")
eww update "${args[@]}" 9>&- >/dev/null 2>&1 || true
open_err=$(eww --no-daemonize open-many --arg "kw-dm-bg:mon=$mon_id" --arg "kw-dm:mon=$mon_id" kw-dm-bg kw-dm 9>&- 2>&1 >/dev/null || true)
case $open_err in
  *"Failed to connect"*)
    dunstctl rule kw-dm-quiet disable >/dev/null 2>&1 || true
    setsid -f "$S/kw-bar-launch.sh" 9>&- >/dev/null 2>&1
    exit 1 ;;
esac
# Only once the window has mapped, so the card has a first frame to drop from.
eww update dm-anim=in 9>&- >/dev/null 2>&1 || true
exit 0
