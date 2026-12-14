#!/usr/bin/env bash
# Toggle Cloudflare WARP. Shows the busy state at once; `warp.sh listen` takes
# over from warp-cli's own status stream. A click while connecting cancels.

if ! command -v warp-cli >/dev/null 2>&1; then
  notify-send -u critical "WARP" "warp-cli not installed"
  exit 1
fi

busy() {
  eww update "warp={\"text\":\"WARP\",\"class\":\"$1\",\"tooltip\":\"$2\",\"alt\":\"$1\"}" 2>/dev/null
}

# Drop a second click within a second of the first (double-clicks).
stamp="${XDG_RUNTIME_DIR:-/tmp}/eww-warp-click"
[ -n "$(find "$stamp" -newermt '-1 second' 2>/dev/null)" ] && exit 0
touch "$stamp"

case "$(eww get warp 2>/dev/null | jq -r '.class // empty')" in
  disconnecting) exit 0 ;;
  connected|connecting)
    busy disconnecting 'Disconnecting from WARP…'
    warp-cli disconnect >/dev/null 2>&1 ;;
  *)
    busy connecting 'Connecting to WARP…'
    warp-cli connect >/dev/null 2>&1 ;;
esac
