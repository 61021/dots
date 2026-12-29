#!/usr/bin/env bash
# Data saver: `metered.sh toggle` flips metered on the active physical connection.
# On saves connection.metered yes; off puts the saved value back to what it was
# before on, and turns metered off until the next reconnect. The tile's
# state comes from nm-listen.py (net.metered); the shell shows it busy until this exits.
# Both fire the 80-kw-metered-downloads dispatcher (stops/starts the download stack).
set -u

active() {
  nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device 2>/dev/null \
    | awk -F: '$3=="connected" && $2 ~ /^(ethernet|wifi|gsm|bt)$/ {print; exit}'
}

line=$(active)
dev=${line%%:*}
conn=$(nmcli -g GENERAL.CON-UUID device show "$dev" 2>/dev/null)
prev="${XDG_STATE_HOME:-$HOME/.local/state}/kw/metered-$conn"

case "${1:-}" in
  toggle)
    [ -z "$conn" ] && exit 0
    case "$(nmcli -g GENERAL.METERED device show "$dev" 2>/dev/null)" in
      yes*) want=no ;;
      *)    want=yes ;;
    esac
    # Never save "no" on off: it overrides the hotspot's metered hint for good.
    if [ "$want" = yes ]; then
      saved=$(nmcli -g connection.metered connection show "$conn")
      [ "$saved" = yes ] || { mkdir -p "${prev%/*}" && echo "$saved" >"$prev"; }
      nmcli connection modify "$conn" connection.metered yes \
        && nmcli device reapply "$dev" >/dev/null 2>&1
    else
      [ -s "$prev" ] && nmcli connection modify "$conn" connection.metered "$(cat "$prev")" && rm -f "$prev"
      nmcli device modify "$dev" connection.metered no >/dev/null 2>&1
    fi
    ;;
esac
