#!/usr/bin/env bash
# Two-click confirmation for destructive power actions.
# First click arms the button (red) for 3s; second click executes.
set -u
action="${1:-}"
case "$action" in reboot|poweroff) ;; *) exit 1 ;; esac

armed="$(eww get power-arm 2>/dev/null || echo '')"
if [ "$armed" = "$action" ]; then
  eww update power-arm='' 2>/dev/null
  ~/.config/eww/scripts/kw-qs.sh close >/dev/null 2>&1 || true
  ~/.local/bin/kw-sound desktop-logout
  exec systemctl "$action"
fi

~/.local/bin/kw-sound -v .7 -g 80 dialog-warning-auth &
eww update "power-arm=$action" 2>/dev/null
(
  sleep 3
  [ "$(eww get power-arm 2>/dev/null)" = "$action" ] && eww update power-arm='' 2>/dev/null
) &
