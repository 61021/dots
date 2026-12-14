#!/usr/bin/env bash
# Streams the active power profile for Quick settings' `deflisten`: the current
# one, then every change power-profiles-daemon announces, whoever made it (the
# menu, F5, a script, ppd itself on low battery).
set -u

powerprofilesctl get 2>/dev/null || echo balanced
while :; do
  stdbuf -oL gdbus monitor --system --dest net.hadess.PowerProfiles \
    --object-path /net/hadess/PowerProfiles 2>/dev/null |
    while IFS= read -r line; do
      case $line in
        *"'ActiveProfile': <'"*)
          line=${line#*"'ActiveProfile': <'"}
          echo "${line%%"'"*}"
          ;;
      esac
    done
  sleep 3  # ppd restarted: subscribe again and resync
  powerprofilesctl get 2>/dev/null
done
