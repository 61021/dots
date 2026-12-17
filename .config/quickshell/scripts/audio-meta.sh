#!/usr/bin/env bash
# Streams what the shell's own PipeWire binding can't tell it, one JSON object
# per change: {"sinks":[{"name","label","icon","active"}],"sources":[{"name","label","active"}],"mic_app":""}.
# sinks: the outputs worth picking, labelled by their active port ("Speakers",
# "HDMI / DisplayPort") or, for Bluetooth and virtual ones, the device's name;
# EasyEffects' own sink is plumbing and left out. mic_app: an app recording
# from a real input ("" when none); streams on a sink's monitor and the mixers'
# own meters don't count.
set -u

state() {
  local def monitors
  def=$(pactl get-default-sink 2>/dev/null)
  defsrc=$(pactl get-default-source 2>/dev/null)
  monitors=$(pactl -f json list sources 2>/dev/null | jq -c '[.[] | select(.monitor_source != "") | .index]' 2>/dev/null)
  jq -cn --arg d "$def" --arg ds "$defsrc" --argjson mon "${monitors:-[]}" \
    --argjson sinks "$(pactl -f json list sinks 2>/dev/null || echo '[]')" \
    --argjson srcs "$(pactl -f json list sources 2>/dev/null || echo '[]')" \
    --argjson outs "$(pactl -f json list source-outputs 2>/dev/null || echo '[]')" '
    {sinks: [$sinks[] | select(.name != "easyeffects_sink") | . as $s
       | ([.ports[]? | select(.name == $s.active_port) | .description][0]) as $port
       | (.name | startswith("bluez")) as $bt
       | {name,
          label: (if (.name | test("^alsa_output\\.pci")) and $port != null then $port
                  else (.description | sub(" (Analog|Digital|Pro) .*$"; "")) end),
          icon: (if $bt or (.name | test("usb")) or (($s.active_port // "") | test("headphone")) then "bt-headphones"
                 elif (($s.active_port // "") | test("hdmi")) then "monitor"
                 else "speaker-high" end),
          active: (.name == $d)}],
     sources: [$srcs[] | select(.monitor_source == "" and .name != "easyeffects_source") | . as $s
       | ([.ports[]? | select(.name == $s.active_port) | .description][0]) as $port
       | {name,
          label: (if (.name | test("^alsa_input\\.pci")) and $port != null then $port
                  else (.description | sub(" (Analog|Digital|Pro) .*$"; "")) end),
          active: (.name == $ds)}],
     mic_app: ([$outs[] | select(.source as $x | $mon | index($x) | not)
       | (.properties["application.name"] // .properties["node.name"] // "An app")
       | select(test("easyeffects|pavucontrol|PulseAudio Volume Control"; "i") | not)][0] // "")}' 2>/dev/null
}

last=""
emit() {
  local now
  now=$(state)
  [ -n "$now" ] && [ "$now" != "$last" ] && { last=$now; echo "$now"; }
}

emit
# pactl ignores SIGPIPE, so without pdeathsig it outlives every shell reload and exhausts pipewire-pulse's client slots.
setpriv --pdeathsig TERM pactl subscribe 2>/dev/null |
while IFS= read -r line; do
  case "$line" in
    *" on sink #"*|*" on source #"*|*" on source-output "*|*" on server"*|*" on card "*)
      while IFS= read -r -t 0.08 _; do :; done
      emit
      ;;
  esac
done
