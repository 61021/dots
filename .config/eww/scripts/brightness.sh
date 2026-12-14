#!/usr/bin/env bash
# Laptop panel brightness for the Quick settings slider. The G14 also exposes a
# dead nvidia_0 backlight that brightnessctl picks by default, so name the AMD one.
#   brightness.sh get        percent
#   brightness.sh set <pct>
#   brightness.sh step <+-pct>   F7/F8, so the slider follows the keys
set -u

DEV='amdgpu_bl*'
WANT="${XDG_RUNTIME_DIR:-/tmp}/kw-bright.want"

get() { brightnessctl -d "$DEV" -m | awk -F, '{ printf "%d\n", $3 * 100 / $5 + 0.5 }'; }

case "${1:-get}" in
  get) get ;;
  step) exec "$0" set "$(( $(get) + ${2:-5} ))" ;;
  set)
    v=${2:-50}; v=${v%%.*}
    [ "${v:-0}" -ge 1 ] 2>/dev/null || v=1
    [ "$v" -le 100 ] || v=100
    # Newest value wins under the lock (see eye-comfort.sh).
    echo "$v" >"$WANT"
    exec 9>"$WANT.lock"
    flock 9
    v=$(cat "$WANT")
    brightnessctl -q -d "$DEV" set "$v%"
    # Keeps the bar's value current, so a reopen shows the new level, not the last poll.
    eww update qs-bright="$v" >/dev/null 2>&1 || true ;;
esac
