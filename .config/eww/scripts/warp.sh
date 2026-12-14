#!/usr/bin/env bash
# eww status for Cloudflare WARP as {"text","class","tooltip","alt"} JSON.
# `warp.sh` prints the state once; `warp.sh listen` prints it, then a line per
# change from `warp-cli -l status`, and toasts a connect that falls back to off.

icon_on=""    # nf-md-cloud_check
icon_off=""   # nf-md-cloud_off_outline
icon_wait="" # nf-md-cloud_sync

json() {
  printf '{"text":"%s","class":"%s","tooltip":"%s","alt":"%s"}\n' \
    "$1" "$2" "$3" "$2"
}

# $1 state from warp-cli, $2 its Reason line (may be empty)
emit() {
  set -- "$1" "${2//[\"\\]/}"  # eww's JSON parse is strict
  case "$1" in
    Connected) json "$icon_on  WARP" connected "WARP connected\n\nLeft-click: disconnect" ;;
    Connecting*) json "$icon_wait  WARP" connecting "Connecting to WARP…${2:+\n$2}" ;;
    Disconnecting) json "$icon_wait  WARP" disconnecting "Disconnecting from WARP…" ;;
    *) json "$icon_off  WARP" disconnected "WARP: ${1:-disconnected}${2:+\n$2}\n\nLeft-click: connect" ;;
  esac
}

if ! command -v warp-cli >/dev/null 2>&1; then
  json "$icon_off  WARP" "missing" "warp-cli not installed"
  [ "${1:-}" = listen ] && exec sleep infinity
  exit 0
fi

current() {
  warp-cli status 2>/dev/null | grep -i 'status update' | head -1 \
    | sed -E 's/.*Status update:\s*//I' | tr -d '\r'
}

if [ "${1:-}" != listen ]; then
  emit "$(current)"
  exit 0
fi

last=""
while :; do
  emit "$(current)"
  state="" prev=""
  # Lines come as "Status update: X" then an optional "Reason: Y"; other updates
  # (Settings Updated, TunnelMtuChanged) are not states and are skipped.
  while IFS= read -r line; do
    line=${line%$'\r'}
    case "$line" in
      "Status update: "*)
        s=${line#Status update: }
        case "$s" in
          Connected|Connecting|Disconnected|Disconnecting) ;;
          *) continue ;;
        esac
        prev=$last state=$s last=$s
        emit "$state" ;;
      "Reason: "*)
        [ -n "$state" ] || continue
        reason=${line#Reason: }
        emit "$state" "$reason"
        if [ "$prev" = Connecting ] && [ "$state" = Disconnected ]; then
          case "$reason" in
            "Manual Disconnection"|"Settings Changed") ;;
            *) notify-send -u normal "WARP couldn't connect" "$reason" >/dev/null 2>&1 ;;
          esac
        fi
        state="" ;;
    esac
  done < <(stdbuf -oL warp-cli -l status 2>/dev/null)
  # warp-cli exits when warp-svc restarts: wait, then resubscribe.
  sleep 3
done
