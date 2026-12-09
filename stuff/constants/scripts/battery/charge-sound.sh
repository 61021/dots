#!/usr/bin/env bash
# Watches AC adapter; plays a sound when the cable is plugged in, and raises a critical toast
# (kw-slash pulses the keyboard red) when it connects and drops 4 times in 2 minutes: a loose plug or cable.
set -u

AC=$(ls /sys/class/power_supply/ 2>/dev/null | while read d; do
  t=$(cat "/sys/class/power_supply/$d/type" 2>/dev/null || echo)
  [ "$t" = "Mains" ] && echo "$d" && break
done)
[ -z "$AC" ] && exit 0

ONLINE="/sys/class/power_supply/$AC/online"
# Event names or absolute paths; kw-sound resolves the theme (Ocean > freedesktop)
# and honors the global "kw-sound off" switch.
SOUND_PLUG="${SOUND_PLUG:-power-plug}"
SOUND_UNPLUG="${SOUND_UNPLUG:-power-unplug}"

play() { ~/.local/bin/kw-sound "$1" >/dev/null 2>&1 & }

FLAPS=4
WINDOW=120
flips=()
warned=0

prev=$(cat "$ONLINE" 2>/dev/null || echo 0)
while sleep 1; do
  cur=$(cat "$ONLINE" 2>/dev/null || echo "$prev")
  if [ "$cur" != "$prev" ]; then
    if [ "$cur" = "1" ]; then
      play "$SOUND_PLUG"
    else
      play "$SOUND_UNPLUG"
    fi
    # Push fresh battery state to eww immediately
    command -v eww >/dev/null && \
      eww update "bar-bat=$(~/.config/eww/scripts/bar/battery.sh)" >/dev/null 2>&1 &
    prev=$cur
    recent=()
    for t in "${flips[@]}" "$EPOCHSECONDS"; do
      (( EPOCHSECONDS - t < WINDOW )) && recent+=("$t")
    done
    flips=("${recent[@]}")
    if (( ${#flips[@]} >= FLAPS && EPOCHSECONDS - warned >= WINDOW )); then
      notify-send -u critical -a battery -h string:x-dunst-stack-tag:charger-flap \
        "Charger keeps disconnecting" "Plugged in and out ${#flips[@]} times in 2 minutes. Check the plug and the cable."
      warned=$EPOCHSECONDS
    fi
  fi
done
