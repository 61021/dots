#!/usr/bin/env bash
# Sound follows the picture, called by display-mode.sh: external-only sends sound to that
# screen's HDMI/DP audio, laptop-only back to the speakers. Extend and mirror leave it alone,
# and so does anything while earphones or a headset are the output (kw-headset owns those).
# Usage: sound-follow.sh external|laptop <connector>
set -uo pipefail
mode=$1 conn=${2:-}

sinks() { pactl -f json list sinks 2>/dev/null; }
current=$(pactl get-default-sink 2>/dev/null)
worn=$(sinks | jq -r --arg s "$current" '.[] | select(.name == $s) |
    (.properties["device.form_factor"] // "") as $f |
    select(($f | test("headset|headphone|hands-?free")) or (.name | startswith("bluez_output."))) | .name')
[ -z "$worn" ] || exit 0

case $mode in
    external)
        # The screen's GPU (e.g. 0000:64:00.0) carries its audio on function .1 of the same device.
        card=$(ls -d /sys/class/drm/card*-"$conn" 2>/dev/null | head -1)
        [ -n "$card" ] || exit 0
        pci=$(basename "$(readlink -f "${card%-"$conn"}/device")")
        base=${pci%.*}
        prefix="alsa_output.pci-${base//:/_}.1.hdmi"
        # WirePlumber brings the HDMI sink up a moment after the screen lights.
        for _ in $(seq 40); do
            target=$(sinks | jq -r --arg p "$prefix" '[.[] | select(.name | startswith($p))][0].name // empty')
            [ -n "$target" ] && break
            sleep 0.25
        done ;;
    laptop)
        target=$(sinks | jq -r '[.[] | select(.name | test("^alsa_output\\.pci-.*analog-stereo$"))][0].name // empty') ;;
    *) exit 0 ;;
esac
if [ -n "${target:-}" ] && [ "$target" != "$current" ]; then
    pactl set-default-sink "$target"
fi
exit 0
