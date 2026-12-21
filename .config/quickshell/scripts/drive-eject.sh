#!/usr/bin/env bash
# Eject an external drive from Quick settings: unmount each partition, then power
# the drive off so it can be unplugged.  drive-eject.sh <disk> <name>
# A mount owned by a systemd unit (the archive drive's /mnt/archive) stops through
# that unit, password-free once polkit/50-kw-drives.rules is installed.
disk=$1 name=${2:-Drive}
S=~/.config/quickshell/scripts
act() { "$S/kw" set driveAct "$(jq -cn --arg d "$disk" --arg t "$1" '{disk: $d, text: $t}')"; }
idle() { "$S/kw" set driveAct '{"disk":"","text":""}'; }
note() { notify-send -a Drives -i ~/.config/quickshell/icons/hard-drive.svg "$@"; }
fail() { # <row text> <toast body>
  act "$1"; note "$name wasn't ejected" "$2"
  (sleep 5; idle) &
  exit 1
}

act "Ejecting…"
sync
while read -r part mp; do
  [ -n "$mp" ] || continue
  unit=$(systemd-escape -p --suffix=mount "$mp")
  if [ -n "$(systemctl show -P FragmentPath "$unit" 2>/dev/null)" ]; then
    systemctl stop --no-ask-password "$unit" 2>/dev/null && continue
    # Without polkit/50-kw-drives.rules it needs a password, and its dialog can't
    # be reached under the menu's backdrop.
    "$S/kw" close
    systemctl stop "$unit" 2>/dev/null && continue
  else
    udisksctl unmount -b "$part" >/dev/null 2>&1 && continue
  fi
  users=$(fuser -m "$mp" 2>/dev/null | xargs -r ps -o comm= -p 2>/dev/null | sort -u | paste -sd, | sed 's/,/, /g')
  if [ -n "$users" ]; then fail "In use by $users" "Close $users and try again."
  else fail "Couldn't unmount" "Unmounting $mp failed."; fi
# Every mount of every partition: udiskie can mount the same one a second time.
done < <(lsblk -lnpo NAME "$disk" | while read -r p; do findmnt -rn -S "$p" -o TARGET | sed "s|^|$p |"; done)

udisksctl power-off -b "$disk" >/dev/null 2>&1 || fail "Couldn't power off" "It's unmounted, so it's safe to unplug."
idle
note "$name can be unplugged"
