#!/usr/bin/env bash
# Audio → JSON: {"icon": "...", "label": "55%", "vol": 55, "muted": false, "mic_muted": false, "mic_app": ""}
# mic_app names an app recording from a real input ("" when none): streams on a
# sink's monitor and the mixers' own meters don't count.
ICONS=~/.config/eww/icons
out=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
vol=$(echo "$out" | awk '{printf "%d", $2*100}')
mic=false
wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q MUTED && mic=true
monitors=$(pactl -f json list sources 2>/dev/null | jq -c '[.[] | select(.monitor_source != "") | .index]' 2>/dev/null)
app=$(pactl -f json list source-outputs 2>/dev/null | jq -r --argjson mon "${monitors:-[]}" '
  [.[] | select(.source as $s | $mon | index($s) | not)
       | (.properties["application.name"] // .properties["node.name"] // "An app")
       | select(test("easyeffects|pavucontrol|PulseAudio Volume Control"; "i") | not)][0] // ""
  | gsub("[\\\\\"]"; "")' 2>/dev/null)
if echo "$out" | grep -q MUTED || [ -z "$vol" ]; then
  printf '{"icon":"%s/speaker-x.svg","label":"%s%%","vol":%s,"muted":true,"mic_muted":%s,"mic_app":"%s"}\n' "$ICONS" "${vol:-0}" "${vol:-0}" "$mic" "$app"
  exit
fi
if   [ "$vol" -ge 66 ]; then ic="speaker-high"
elif [ "$vol" -ge 33 ]; then ic="speaker-low"
elif [ "$vol" -gt  0 ]; then ic="speaker-low"
else                          ic="speaker-none"
fi
printf '{"icon":"%s/%s.svg","label":"%s%%","vol":%s,"muted":false,"mic_muted":%s,"mic_app":"%s"}\n' "$ICONS" "$ic" "$vol" "$vol" "$mic" "$app"
