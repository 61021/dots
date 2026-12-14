#!/usr/bin/env bash
# Wi-Fi actions for the Quick settings menu. The shell tracks busy and error
# state itself: each action exits 0 on success, or prints the message to show
# and exits 1. Saved networks are addressed by profile UUID (names are not SSIDs).
#   wifi.sh connect-saved <ssid> <uuid>
#   wifi.sh connect-open <ssid>
#   wifi.sh connect-pass <ssid>          password on stdin
#   wifi.sh disconnect <active uuid>
#   wifi.sh forget <uuid>...
#   wifi.sh radio on|off
set -u
KW="$HOME/.local/bin/kw-sound"

fail() { "$KW" -v .75 outcome-failure; echo "$1"; exit 1; }
ok() { "$KW" -v .75 outcome-success; exit 0; }
# Wi-Fi profiles only: a VPN or WARP profile that appears meanwhile is not ours to delete.
uuids() { nmcli -t -f UUID,TYPE connection show 2>/dev/null | awk -F: '$2 == "802-11-wireless" { print $1 }' | sort; }
# A failed connect must never leave a profile behind: secretless profiles make
# NetworkManager summon agent password popups later.
drop_new_profiles() { # <uuid list from before the attempt>
  comm -13 <(printf '%s\n' "$1") <(uuids) | while read -r u; do
    [ -n "$u" ] && nmcli connection delete uuid "$u" >/dev/null 2>&1
  done
}

case "${1:-}" in
  connect-saved)
    nmcli -w 15 connection up uuid "$3" >/dev/null 2>&1 && ok
    # no `device wifi connect` fallback: on a secured network it creates a
    # secretless autoconnect profile and summons a password popup
    fail "Could not connect to $2. Right-click it to forget, then retry."
    ;;
  connect-open)
    before="$(uuids)"
    nmcli -w 15 device wifi connect "$2" >/dev/null 2>&1 && ok
    drop_new_profiles "$before"
    fail "Could not connect to $2."
    ;;
  connect-pass)
    IFS= read -r pass || true
    [ -n "$pass" ] || { echo "Enter the password."; exit 1; }
    before="$(uuids)"
    nmcli -w 20 device wifi connect "$2" password "$pass" >/dev/null 2>&1 && ok
    drop_new_profiles "$before"
    fail "Wrong password. Try again."
    ;;
  disconnect)
    nmcli connection down uuid "${2:-}" >/dev/null 2>&1 \
      || nmcli device disconnect "$(nmcli -t -f DEVICE,TYPE device status | awk -F: '$2=="wifi"{print $1; exit}')" >/dev/null 2>&1
    ;;
  forget)
    shift
    for u in "$@"; do nmcli connection delete uuid "$u" >/dev/null 2>&1; done
    ;;
  radio)
    case "${2:-}" in on|off) nmcli radio wifi "$2" ;; *) exit 1 ;; esac
    ;;
esac
