#!/usr/bin/env bash
# Open the dev2-uat VPN profile in nm-connection-editor (VPN tile right-click).
# The tile's state comes from nm-listen.py; vpn-toggle.sh connects.
set -u

uuid=$(nmcli -g connection.uuid connection show dev2-uat-vpn 2>/dev/null)
setsid -f nm-connection-editor ${uuid:+--edit="$uuid"} >/dev/null 2>&1
