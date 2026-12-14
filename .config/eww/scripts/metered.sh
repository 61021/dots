#!/usr/bin/env bash
# Data saver: `metered.sh toggle` flips metered on the active physical connection.
# On saves connection.metered yes; off is a runtime-only override. The tile's
# state comes from nm-listen.py (net.metered); metered-pending covers the gap.
# Both fire the 80-kw-metered-downloads dispatcher (stops/starts the download stack).
set -u

active() {
  nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device 2>/dev/null \
    | awk -F: '$3=="connected" && $2 ~ /^(ethernet|wifi|gsm|bt)$/ {print; exit}'
}

line=$(active)
dev=${line%%:*}
conn=${line#*:*:*:}

case "${1:-}" in
  toggle)
    [ -z "$line" ] && exit 0
    case "$(nmcli -g GENERAL.METERED device show "$dev" 2>/dev/null)" in
      yes*) want=no ;;
      *)    want=yes ;;
    esac
    eww update "metered-pending=$want" 2>/dev/null
    # Off is for this session only: a saved "no" overrides the hotspot's metered hint for good.
    if [ "$want" = yes ]; then
      nmcli connection modify "$conn" connection.metered yes \
        && nmcli device reapply "$dev" >/dev/null 2>&1
    else
      nmcli device modify "$dev" connection.metered no >/dev/null 2>&1
    fi
    eww update metered-pending= 2>/dev/null
    ;;
esac
