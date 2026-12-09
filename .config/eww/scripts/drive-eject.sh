#!/usr/bin/env bash
# Eject an external drive from Quick settings: unmount each partition, then power
# the drive off so it can be unplugged.  drive-eject.sh <disk> <name>
# A mount owned by a systemd unit (the archive drive's /mnt/archive) stops through
# that unit; polkit asks for the password unless polkit/50-kw-drives.rules is installed.
disk=$1 name=${2:-Drive}
S=~/.config/eww/scripts
act() { eww update "drive-act={\"disk\":\"$disk\",\"text\":\"$1\"}" >/dev/null 2>&1 || true; }
note() { notify-send -a Drives -i ~/.config/eww/icons/hard-drive.svg "$@"; }
fail() { # <row text> <toast body>
  act "$1"; note "$name wasn't ejected" "$2"
  (sleep 5; eww update 'drive-act={"disk":"","text":""}' >/dev/null 2>&1) &
  exit 1
}

act "Ejecting…"
sync
while read -r part mp; do
  [ -n "$mp" ] || continue
  unit=$(systemd-escape -p --suffix=mount "$mp")
  if [ -n "$(systemctl show -P FragmentPath "$unit" 2>/dev/null)" ]; then
    # A password dialog can't be reached under the menu's backdrop.
    pkcheck --action-id org.freedesktop.systemd1.manage-units --process $$ \
      --detail unit "$unit" --detail verb stop >/dev/null 2>&1 || "$S/kw-qs.sh" close
    systemctl stop "$unit" 2>/dev/null && continue
  else
    udisksctl unmount -b "$part" >/dev/null 2>&1 && continue
  fi
  users=$(fuser -m "$mp" 2>/dev/null | xargs -r ps -o comm= -p 2>/dev/null | sort -u | paste -sd, | sed 's/,/, /g')
  if [ -n "$users" ]; then fail "In use by $users" "Close $users and try again."
  else fail "Couldn't unmount" "Unmounting $mp failed."; fi
done < <(lsblk -lnpo NAME,MOUNTPOINT "$disk")

udisksctl power-off -b "$disk" >/dev/null 2>&1 || fail "Couldn't power off" "It's unmounted, so it's safe to unplug."
eww update 'drive-act={"disk":"","text":""}' >/dev/null 2>&1
note "$name can be unplugged"
