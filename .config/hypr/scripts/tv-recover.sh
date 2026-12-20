#!/usr/bin/env bash
# Run by monitor-watch.py when the TCL TV (re)appears, e.g. powering back on after a power cut.
# It often reconnects at HDMI 1.4 rates (4K30 only) and EasyEffects stays unlinked from the HDMI sink,
# so: re-probe the port until 4K60 is offered, then set it; restore sound; warn when the NVIDIA
# driver has stopped flipping frames, which only a full shutdown clears.
set -uo pipefail

mons() { timeout 5 hyprctl -j monitors all; }
toast() {
  notify-send -a kw-notify -u "$1" -i "$HOME/.config/quickshell/icons/notify/warning-circle.svg" "TV" "$2" 2>/dev/null || true
}

tv=$(mons | jq -r '.[] | select(.description | contains("Beyond TV")) | .name' | head -1)
[[ -n $tv ]] || exit 0
# After a power cut the TV boots to its home screen: put it back on the laptop's input (HDMI 1).
setsid -f "$HOME/.local/bin/kw-tv-hdmi" --after-boot >/dev/null 2>&1
status=$(compgen -G "/sys/class/drm/card*-$tv/status" | head -1)

has60() { mons | jq -e --arg n "$tv" '.[] | select(.name == $n) | .availableModes | index("4096x2160@59.94Hz")' >/dev/null; }

# A jammed driver takes no frames: grim then blocks forever, and more mode changes can freeze the laptop.
if ! timeout 8 grim -o "$tv" -t ppm - >/dev/null 2>&1; then
  echo "tv-recover: $tv takes no frames (NVIDIA flip timeout); leaving it alone"
  toast critical "The TV picture is stuck (NVIDIA driver). Save your work and shut down fully; a restart won't clear it."
  exit 0
fi

if ! has60; then
  # The TV caps the link while it is still booting; ask again once it is up.
  for wait in 10 10 15 20; do
    sleep "$wait"
    if [[ -w $status ]]; then
      echo detect >"$status"
      sleep 3
    fi
    has60 && break
  done
  if has60; then
    echo "tv-recover: 4K60 offered again on $tv; applying the profile"
    timeout 90 "$HOME/.config/hypr/scripts/apply-monitor-profile.sh" >/dev/null
  else
    [[ -w $status ]] || echo "tv-recover: $status is not writable (udev rule 74-kw-hdmi-reprobe.rules missing?)"
    echo "tv-recover: $tv still capped at 4K30"
    toast normal "The TV came back at 30 Hz. Unplug the HDMI at the laptop for 5 seconds and plug it back in; the rest is automatic."
  fi
fi

# EasyEffects holds every app stream and keeps the old HDMI sink when the TV comes back. Its links
# can't tell us (it drops them while nothing plays), so restart it whenever the TV is the output.
sink=$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | sed -n 's/.*node\.name = "\(.*\)"/\1/p')
if [[ $sink == *hdmi* ]] && pgrep -x easyeffects >/dev/null; then
  echo "tv-recover: restarting EasyEffects for $sink"
  easyeffects -q
  sleep 2
  hyprctl eval 'hl.exec_cmd("easyeffects --hide-window")' >/dev/null
fi
