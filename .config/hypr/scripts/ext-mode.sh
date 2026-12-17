#!/usr/bin/env bash
# Print "<mode> <scale>" for an external output: its native resolution at the highest refresh it
# offers, scaled so a 4K TV reads like the laptop. EDID often lists 4K30 first (the LG did), so
# "preferred" alone leaves a TV at 30 Hz.
#   ext-mode.sh DP-2  ->  3840x2160@60.00 2.0
set -euo pipefail

out=$1
mon=$(hyprctl -j monitors all | jq --arg n "$out" '.[] | select(.name == $n)')
[[ -n $mon ]] || { echo "preferred 1.0"; exit 0; }

# The TCL TV crops every 3840-wide mode (its Overscan switch is locked on HDMI) and shows cinema 4K
# whole; when its link comes up capped, 4K60 isn't offered and pushing it leaves the TV grey.
if jq -e '.description | contains("Beyond TV")' <<<"$mon" >/dev/null; then
  if jq -e '.availableModes | index("4096x2160@59.94Hz")' <<<"$mon" >/dev/null; then
    echo "4096x2160@59.94 2.0"
  else
    echo "preferred 2.0"
  fi
  exit 0
fi

jq -r '
  (.availableModes[0] | split("@")[0]) as $res
  | [.availableModes[] | select(startswith($res + "@")) | split("@")[1] | rtrimstr("Hz") | tonumber]
  | max as $hz
  | ($res | split("x")[0] | tonumber) as $w
  | "\($res)@\($hz) \(if $w >= 3840 then "2.0" elif $w >= 2560 then "1.5" else "1.0" end)"
' <<<"$mon"
