#!/usr/bin/env bash
# Bar battery (battery.sh JSON) on every UPower change instead of a 30 s poll,
# so plugging the charger shows at once. Pushes Quick settings' bat-detail too.
set -u

S=~/.config/eww/scripts
last=""

emit() {
  local now
  now=$("$S/bar/battery.sh")
  if [ "$now" != "$last" ]; then
    printf '%s\n' "$now"
    last=$now
    eww update "bat-detail=$("$S/battery-detail.sh")" >/dev/null 2>&1 || true
  fi
}

while :; do
  emit
  while IFS= read -r _; do
    # UPower sends changes in bursts: settle, then read once.
    while IFS= read -r -t 0.3 _; do :; done
    emit
  done < <(stdbuf -oL upower --monitor 2>/dev/null)
  sleep 3
done
