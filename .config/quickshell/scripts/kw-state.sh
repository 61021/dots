#!/usr/bin/env bash
# Single source of truth for Quick settings toggle states, as {"state","detail"} JSON.
# state: "connected"/"disconnected"; detail: short text the tile shows instead
# of On/Off ("" = plain On/Off). The shell reads it when it opens and after each toggle.
set -u

out() { jq -cn --arg s "$1" --arg d "${2:-}" '{state: $s, detail: $d}'; }

case "${1:-}" in
  bt)
    if rfkill list bluetooth | grep -q 'Soft blocked: no'; then
      mapfile -t names < <(timeout 2 bluetoothctl devices Connected 2>/dev/null | sed -n 's/^Device [0-9A-F:]\{17\} //p')
      case ${#names[@]} in
        0) out connected ;;
        1) out connected "${names[0]}" ;;
        *) out connected "${#names[@]} devices" ;;
      esac
    else
      out disconnected
    fi ;;
  dnd)
    if [ "$(dunstctl is-paused)" = "true" ]; then
      n=$(dunstctl count waiting 2>/dev/null || echo 0)
      [ "${n:-0}" -gt 0 ] 2>/dev/null && out disconnected "$n waiting" || out disconnected
    else
      out connected
    fi ;;
  eye)  ~/.config/quickshell/scripts/eye-comfort.sh get ;;
  tv)   out "$(~/.config/quickshell/scripts/tv-mode.sh get)" ;;
  away) out "$(~/.config/quickshell/scripts/away-mode.sh get)" "$(~/.config/quickshell/scripts/away-mode.sh detail)" ;;
  *)    out disconnected ;;
esac
