#!/usr/bin/env bash
# Default speaker volume for the Quick settings bar. Moving it unmutes, as on a
# phone; no tick sound (eww controls stay silent).
#   volume.sh set <0-100>
set -u

WANT="${XDG_RUNTIME_DIR:-/tmp}/kw-vol.want"

[ "${1:-}" = set ] || exit 1
v=${2:-0}; v=${v%%.*}
[ "${v:-0}" -ge 0 ] 2>/dev/null || v=0
[ "$v" -le 100 ] || v=100
# Newest value wins under the lock (see eye-comfort.sh).
echo "$v" >"$WANT"
exec 9>"$WANT.lock"
flock 9
wpctl set-mute @DEFAULT_AUDIO_SINK@ 0
wpctl set-volume @DEFAULT_AUDIO_SINK@ "$(cat "$WANT")%"
