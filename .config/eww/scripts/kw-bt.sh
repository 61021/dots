#!/usr/bin/env bash
# Toggle the kw-bt panel on the focused monitor (same pattern as kw-wifi.sh).
# The open flag tells bt-listen.py to scan even if it starts after the panel.
set -euo pipefail

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/kw-bt-toggle.lock"
flock -n 9 || exit 0

FLAG="${XDG_RUNTIME_DIR:-/tmp}/kw-bt.open"
send() { ~/.config/eww/scripts/bt/bt-action.sh "$1" 9>&- || true; }
open_surfaces() { hyprctl layers 2>/dev/null | grep -c 'namespace: kw-bt' || true; }

if [ "${1:-}" = "close" ] || [ "$(open_surfaces)" -gt 0 ]; then
  rm -f "$FLAG"
  send close
  eww close kw-bt kw-bt-bg 9>&- >/dev/null 2>&1 || true
  eww update kw-bt-forget='' 9>&- >/dev/null 2>&1 || true
  exit 0
fi

touch "$FLAG"
hyprctl layers 2>/dev/null | grep -q 'namespace: kw-wifi' && ~/.config/eww/scripts/kw-wifi.sh close 9>&- || true
mon_id="$(hyprctl -j monitors | jq -r '[to_entries[] | select(.value.focused)][0].key // 0')"
# A reply slower than the CLI's 100ms timeout still opens the panel; only an unreachable daemon is a failure.
open_err=$(eww --no-daemonize open-many --arg "kw-bt-bg:mon=$mon_id" --arg "kw-bt:mon=$mon_id" kw-bt-bg kw-bt 9>&- 2>&1 >/dev/null || true)
case $open_err in *"Failed to connect"*) setsid -f ~/.config/eww/scripts/kw-bar-launch.sh 9>&- >/dev/null 2>&1; exit 1 ;; esac
send open
