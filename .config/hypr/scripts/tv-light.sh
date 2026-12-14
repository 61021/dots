#!/usr/bin/env bash
# With nvidia-modeset disable_hdmi_frl=1 the TV sometimes won't light straight into a 4K60 mode:
# Hyprland lists the output as on while sysfs keeps it disabled. Starting at 4K30 and stepping up
# works. Usage: tv-light.sh <output> <mode>; exit 1 when the TV stays dark.
set -uo pipefail
out=$1 mode=$2
sys=$(compgen -G "/sys/class/drm/card*-$out/enabled" | head -1)
[[ -n $sys ]] || exit 0
lit() {
  for _ in $(seq 16); do
    [[ $(<"$sys") == enabled ]] && return 0
    sleep 0.25
  done
  return 1
}
lit && exit 0
for _ in 1 2 3; do
  timeout 8 hyprctl eval "hl.monitor({ output = [[$out]], mode = [[3840x2160@30]] })" >/dev/null
  lit || continue
  timeout 8 hyprctl eval "hl.monitor({ output = [[$out]], mode = [[$mode]] })" >/dev/null
  sleep 1
  lit && exit 0
done
echo "tv-light: $out stays dark"
exit 1
