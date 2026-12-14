#!/usr/bin/env bash
# F5 (fan key): next power profile through power-profiles-daemon. asusd follows
# ppd (platform profile, boost); `asusctl profile next` changed the platform
# profile behind ppd's back, so the tile and the CPU boost cap went stale.
set -u

case "$(powerprofilesctl get)" in
  power-saver) next=balanced name=Balanced ;;
  balanced) next=performance name=Performance ;;
  *) next=power-saver name="Power saver" ;;
esac
powerprofilesctl set "$next" || exit 1
eww update "power-profile=$next" >/dev/null 2>&1 || true
notify-send -a kw-notify -h string:x-dunst-stack-tag:profile "Power profile" "$name"
