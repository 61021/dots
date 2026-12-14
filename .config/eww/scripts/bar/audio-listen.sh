#!/usr/bin/env bash
# Streams audio state for the bar's `deflisten`.
# Emits on sink/source/server changes (volume, mute, mic mute, default-device switch)
# and when an app starts or stops recording.
set -u

# The output list goes to its own variable, and only when it changes, so a
# volume drag never rebuilds the Quick settings menu rows.
sinks=""
emit() {
  ~/.config/eww/scripts/bar/audio.sh
  local now
  now=$(~/.config/eww/scripts/bar/audio-sinks.sh)
  if [ "$now" != "$sinks" ]; then
    sinks=$now
    eww update "audio-sinks=$now" >/dev/null 2>&1 || sinks=""
  fi
}

emit
pactl subscribe 2>/dev/null |
while IFS= read -r line; do
  case "$line" in
    *" on sink "*|*" on source "*|*" on source-output "*|*" on server"*)
      # Coalesce volume-key repeats.
      while IFS= read -r -t 0.05 _; do :; done
      emit
      ;;
  esac
done
