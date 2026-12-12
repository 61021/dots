#!/usr/bin/env bash
# Eye comfort = hyprsunset's colour temperature over IPC. hyprland.lua starts the
# daemon at 6500K, which is neutral, so 6500K means off.
# Strength 0-100 maps 6500K..2500K linearly in mireds, so every step of the
# Quick settings slider looks about as big as the next.
#   eye-comfort.sh toggle       off <-> the last strength used (default 50, ~3600K)
#   eye-comfort.sh set <0-100>  the slider; 0 turns it off
#   eye-comfort.sh get          {"state","detail","strength"} for Quick settings
set -u

SAVED="${XDG_STATE_HOME:-$HOME/.local/state}/kw/eye-comfort"
WANT="${XDG_RUNTIME_DIR:-/tmp}/kw-eye.want"
DEFAULT=50

kelvin() { awk -v s="$1" 'BEGIN { lo = 1e6 / 6500; hi = 1e6 / 2500; printf "%d", 1e6 / (lo + s * (hi - lo) / 100) + 0.5 }'; }
strength() { awk -v k="$1" 'BEGIN { lo = 1e6 / 6500; hi = 1e6 / 2500; s = (1e6 / k - lo) * 100 / (hi - lo); printf "%d", s < 0 ? 0 : s + 0.5 }'; }
saved() { local s; s=$(cat "$SAVED" 2>/dev/null); [ "${s:-0}" -gt 0 ] 2>/dev/null && echo "$s" || echo "$DEFAULT"; }

json() { # <strength>
  if [ "$1" -gt 0 ]; then
    jq -cn --arg d "$(( ($(kelvin "$1") + 50) / 100 * 100 ))K" --argjson s "$1" '{state: "connected", detail: $d, strength: $s}'
  else
    echo '{"state":"disconnected","detail":"","strength":0}'
  fi
}

# Slider drags fire one call per step, all at once: the newest value is written
# first and whoever holds the lock applies whatever is newest, so a slow call
# can never land an old value last.
apply() { # <strength>
  echo "$1" >"$WANT"
  exec 9>"$WANT.lock"
  flock 9
  local s; s=$(cat "$WANT")
  pgrep -x hyprsunset >/dev/null || { hyprctl eval 'hl.exec_cmd("hyprsunset -t 6500")' >/dev/null 2>&1; sleep 0.4; }
  if [ "$s" -gt 0 ]; then
    hyprctl hyprsunset temperature "$(kelvin "$s")" >/dev/null 2>&1
    mkdir -p "${SAVED%/*}" && echo "$s" >"$SAVED"
  else
    hyprctl hyprsunset temperature 6500 >/dev/null 2>&1
  fi
  eww update "eye-state=$(json "$s")" >/dev/null 2>&1 || true
}

current() { # strength now on screen; the saved one when it is what's showing
  local k; k=$(hyprctl hyprsunset temperature 2>/dev/null)
  [ -n "$k" ] && [ "$k" -lt 6500 ] 2>/dev/null || { echo 0; return; }
  local s; s=$(saved)
  [ "$(kelvin "$s")" = "$k" ] && echo "$s" || strength "$k"
}

case "${1:-get}" in
  get) json "$(current)" ;;
  set) v=${2:-0}; v=${v%%.*}; [ "${v:-0}" -gt 100 ] 2>/dev/null && v=100; [ "${v:-0}" -gt 0 ] 2>/dev/null || v=0; apply "$v" ;;
  toggle) if [ "$(current)" -gt 0 ]; then apply 0; else apply "$(saved)"; fi ;;
esac
