#!/usr/bin/env bash
# Sound outputs for the Quick settings menu: [{"name","label","icon","active"}].
# The label is what GNOME shows: the active port ("Speakers", "Headphones",
# "HDMI / DisplayPort"), or the device's own name for Bluetooth and virtual sinks.
# EasyEffects' own sink is left out: it is plumbing, never a place to listen.
def=$(pactl get-default-sink 2>/dev/null)
pactl -f json list sinks 2>/dev/null | jq -c --arg d "$def" '
  [.[] | select(.name != "easyeffects_sink") | . as $s
   | ([.ports[]? | select(.name == $s.active_port) | .description][0]) as $port
   | (.name | startswith("bluez")) as $bt
   | {name,
      label: (if $bt or $port == null then .description else $port end),
      icon: (if $bt or (($s.active_port // "") | test("headphone")) then "bt-headphones"
             elif (($s.active_port // "") | test("hdmi")) then "monitor"
             else "speaker-high" end),
      active: (.name == $d)}]' 2>/dev/null || echo '[]'
