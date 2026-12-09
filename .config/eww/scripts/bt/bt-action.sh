#!/usr/bin/env bash
# Panel actions for kw-bt: everything goes to bt-listen.py over its FIFO, except
# the forget arming (an eww var) and opening blueman.
set -u
FIFO="${XDG_RUNTIME_DIR:-/tmp}/kw-bt.fifo"

send() {
  # The listener holds the FIFO open; timeout guards against it not running.
  [ -p "$FIFO" ] && timeout 1 sh -c 'printf "%s\n" "$1" > "$2"' _ "$*" "$FIFO"
}

case "${1:-}" in
  forget)
    if [ "$(eww get kw-bt-forget)" = "$2" ]; then
      eww update kw-bt-forget=''
      send forget "$2"
    else
      eww update kw-bt-forget="$2"
      sleep 3
      [ "$(eww get kw-bt-forget)" = "$2" ] && eww update kw-bt-forget=''
    fi ;;
  settings)
    ~/.config/eww/scripts/kw-qs.sh close
    setsid -f blueman-manager >/dev/null 2>&1 ;;
  *) send "$@" ;;
esac
