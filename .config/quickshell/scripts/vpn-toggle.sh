#!/usr/bin/env bash
# The dev2-uat OpenVPN connection, for the Quick settings VPN tile.
#   vpn-toggle.sh need   prints "password" when the keyring holds none yet
#   vpn-toggle.sh up     the authenticator code on stdin line 1, a typed password
#                        on line 2 (empty = use the saved one). Exits 0 once
#                        connected, or prints the line to show and exits 1.
#   vpn-toggle.sh down
# The server uses OpenVPN's static challenge, which NM-openvpn can't send, so the
# password goes out pre-encoded as SCRV1:base64(password):base64(code).
# The account password lives in the GNOME keyring; NM stores none (password-flags=2).
# The tile's state comes from nm-listen.py; the shell shows it busy while `up` runs.

conn="dev2-uat-vpn"
keyring=(service dev2-uat-vpn account vpn)
state_dir="${XDG_RUNTIME_DIR:-/tmp}/kw-vpn"
mkdir -p "$state_dir"
chmod 700 "$state_dir"
log="$state_dir/nmcli.log"
pwfile="$state_dir/secrets"

case "${1:-}" in
  need)
    [ -n "$(secret-tool lookup "${keyring[@]}" 2>/dev/null)" ] || echo password
    ;;
  down)
    nmcli connection down "$conn" >/dev/null 2>&1
    ;;
  up)
    IFS= read -r otp || true
    IFS= read -r typed || true
    otp=$(printf '%s' "$otp" | tr -cd '0-9')
    [ -n "$otp" ] || { echo "Enter the code from your authenticator."; exit 1; }
    store=0
    if [ -n "$typed" ]; then
      password=$typed store=1
    else
      password=$(secret-tool lookup "${keyring[@]}" 2>/dev/null)
    fi
    [ -n "$password" ] || { echo "Enter the VPN password too."; exit 1; }

    umask 077
    printf 'vpn.secrets.password:SCRV1:%s:%s\n' \
      "$(printf '%s' "$password" | base64 -w0)" \
      "$(printf '%s' "$otp" | base64 -w0)" > "$pwfile"
    # After AUTH_FAILED, NM asks for secrets again and nmcli re-answers from the
    # file, so one bad login repeats until the server locks the account.
    since="@$(date +%s)"
    (
      while sleep 0.5; do
        if journalctl -u NetworkManager --since "$since" -o cat 2>/dev/null | grep -q 'AUTH_FAILED'; then
          nmcli connection down "$conn" >/dev/null 2>&1
          exit
        fi
      done
    ) &
    watcher=$!
    nmcli connection up "$conn" passwd-file "$pwfile" > "$log" 2>&1
    rc=$?
    kill "$watcher" 2>/dev/null
    shred -u "$pwfile" 2>/dev/null || rm -f "$pwfile"

    if [ $rc -eq 0 ]; then
      if [ "$store" = 1 ]; then
        printf '%s' "$password" | secret-tool store --label="dev2-uat VPN" "${keyring[@]}"
      fi
      exit 0
    fi
    journalctl -u NetworkManager --since "$since" -o short 2>/dev/null | grep nm-openvpn >> "$log"
    if grep -q 'AUTH_FAILED' "$log"; then
      echo "Sign-in refused. Check the code; if the password changed, type the new one."
    else
      echo "Couldn't connect. The log is in $log."
    fi
    exit 1
    ;;
  *)
    exit 2
    ;;
esac
