#!/usr/bin/env bash
# Toggle Cloudflare WARP. The tile shows Connecting…/Disconnecting… at once and
# a detached watcher pushes the real state when warp-cli settles.

warp_sh=~/.config/eww/scripts/warp.sh
lock="${XDG_RUNTIME_DIR:-/tmp}/eww-warp-toggle.lock"

if ! command -v warp-cli >/dev/null 2>&1; then
  notify-send -u critical "WARP" "warp-cli not installed"
  exit 1
fi

state() {
  warp-cli status 2>/dev/null | grep -i 'status update' | head -1 \
    | sed -E 's/.*Status update:\s*//I' | tr -d '\r'
}

busy_json() {
  printf '{"text":"WARP","class":"%s","tooltip":"%s","alt":"%s"}' "$1" "$2" "$1"
}

if [ "${1:-}" = "--watch" ]; then
  target="$2"
  if [ "$target" = Connected ]; then
    warp-cli connect >/dev/null 2>&1
  else
    warp-cli disconnect >/dev/null 2>&1
  fi
  for _ in $(seq 60); do
    [ "$(state)" = "$target" ] && break
    sleep 0.5
  done
  eww update "warp=$($warp_sh)" 2>/dev/null
  if [ "$(state)" != "$target" ]; then
    notify-send -u normal "WARP" "Still $(state | tr '[:upper:]' '[:lower:]') after 30 s."
  fi
  exit 0
fi

# A flip is already running: ignore the extra click. The watcher inherits fd 9,
# so the lock holds until it finishes.
exec 9>"$lock"
flock -n 9 || exit 0

if [ "$(state)" = Connected ]; then
  target=Disconnected
  eww update "warp=$(busy_json disconnecting 'Disconnecting from WARP…')" 2>/dev/null
else
  target=Connected
  eww update "warp=$(busy_json connecting 'Connecting to WARP…')" 2>/dev/null
fi

setsid -f "$0" --watch "$target" >/dev/null 2>&1
