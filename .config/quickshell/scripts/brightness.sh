#!/usr/bin/env bash
# Brightness for the Quick settings slider and the F7/F8 keys. With the laptop
# panel on it is the panel's backlight (the G14 also exposes a dead nvidia_0
# backlight that brightnessctl picks by default, so name the AMD one). With the
# panel off (docked) it is every external monitor that answers DDC/CI.
#   brightness.sh get        percent; nothing and exit 1 when no screen can be set
#   brightness.sh set <pct>
#   brightness.sh step <+-pct>   F7/F8, so the slider follows the keys
set -u

DEV='amdgpu_bl*'
RUN=${XDG_RUNTIME_DIR:-/tmp}
WANT="$RUN/kw-bright.want"
BUSES="$RUN/kw-ddc.buses"

names() { hyprctl monitors -j 2>/dev/null | jq -r '[.[].name] | sort | join(" ")'; }
panel() { case " $(names)" in *" eDP"*) return 0 ;; esac; return 1; }
# "bus:max" for each monitor that answers DDC/CI. Finding them takes a second
# or two, so the answer is kept until the set of screens changes.
buses() {
  local now b max
  now=$(names)
  if [ "$(sed -n 1p "$BUSES" 2>/dev/null)" != "$now" ]; then
    {
      echo "$now"
      for b in $(ddcutil detect --brief 2>/dev/null | awk '/^Display/ { ok = 1 } /^Invalid/ { ok = 0 } ok && /I2C bus:/ { sub(".*i2c-", ""); print }'); do
        max=$(ddcutil getvcp 10 --brief --bus "$b" 2>/dev/null | awk '$1 == "VCP" { print $5 }')
        [ "${max:-0}" -gt 0 ] 2>/dev/null && printf '%s:%s ' "$b" "$max"
      done
      echo
    } >"$BUSES.new" && mv "$BUSES.new" "$BUSES"
  fi
  sed -n 2p "$BUSES"
}
get() {
  if panel; then
    brightnessctl -d "$DEV" -m | awk -F, '{ printf "%d\n", $3 * 100 / $5 + 0.5 }'
    return
  fi
  local first
  first=$(buses); first=${first%% *}
  [ -n "$first" ] || return 1
  ddcutil getvcp 10 --brief --bus "${first%:*}" 2>/dev/null |
    awk '$1 == "VCP" && $5 > 0 { printf "%d\n", $4 * 100 / $5 + 0.5; ok = 1 } END { exit !ok }'
}
apply() {
  if panel; then
    brightnessctl -q -d "$DEV" set "$1%"
    return
  fi
  local e list
  list=$(buses)
  [ -n "${list// /}" ] || return 1
  for e in $list; do
    ddcutil setvcp 10 "$(( $1 * ${e#*:} / 100 ))" --bus "${e%:*}" --noverify 2>/dev/null &
  done
  wait
}

case "${1:-get}" in
  get) get ;;
  step)
    # A monitor is slow to answer, so a run of key presses counts from the
    # value last asked for; the panel is read each time.
    base=""
    panel || [ -n "$(find "$WANT" -mmin +1 2>/dev/null)" ] || base=$(cat "$WANT" 2>/dev/null)
    [ -n "$base" ] || base=$(get) || exit 1
    exec "$0" set "$(( base + ${2:-5} ))" ;;
  set)
    v=${2:-50}; v=${v%%.*}
    [ "${v:-0}" -ge 1 ] 2>/dev/null || v=1
    [ "$v" -le 100 ] || v=100
    # Newest value wins under the lock (see eye-comfort.sh).
    echo "$v" >"$WANT"
    exec 9>"$WANT.lock"
    flock 9
    v=$(cat "$WANT")
    apply "$v" || exit 1
    # The slider follows: F7/F8 and other callers change it behind the shell's back.
    "${0%/*}/kw" set brightness "$v" ;;
esac
