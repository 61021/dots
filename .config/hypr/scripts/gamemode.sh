#!/usr/bin/env sh
# Game mode: strip animations/blur/shadows/gaps for performance.
# Usage: gamemode.sh [on|off|toggle]  (default toggle; kw-game-power calls on/off)
# Runtime tweaks go through `hyprctl eval`/`repl`: the Lua config manager
# rejects `hyprctl keyword`/`getoption`-style paths.
animations=$(hyprctl repl 'hl.get_config("animations.enabled")' 2>/dev/null)
case "${1:-toggle}" in
    on) [ "$animations" = "true" ] || exit 0; want=on ;;
    off) [ "$animations" = "true" ] && exit 0; want=off ;;
    *) if [ "$animations" = "true" ]; then want=on; else want=off; fi ;;
esac

# XWayland only picks up a zero-scaling change when an output is re-sent: nudge each
# scaled monitor's scale and put it back.
resend_outputs() {
    hyprctl monitors -j | jq -r '.[] | select(.scale != 1) | "\(.name) \(.width)x\(.height)@\(.refreshRate) \(.x)x\(.y) \(.scale) \(if .vrr then 1 else 0 end)"' |
        while read -r name mode pos scale vrr; do
            for s in 1 "$scale"; do
                hyprctl eval "hl.monitor({ output = \"$name\", mode = \"$mode\", position = \"$pos\", scale = $s, vrr = $vrr })" >/dev/null
            done
        done
}

if [ "$want" = on ]; then
    hyprctl eval '
        hl.config({
            animations = { enabled = false },
            decoration = {
                shadow = { enabled = false },
                blur = { enabled = false },
                fullscreen_opacity = 1,
                rounding = 0,
            },
            general = {
                gaps_in = 0,
                gaps_out = 0,
                border_size = 1,
            },
            -- games get the panel at 2880x1800 instead of 1440x900 scaled up
            xwayland = { force_zero_scaling = true },
        })
        hl.animation({ leaf = "borderangle", enabled = false })
    ' >/dev/null
    resend_outputs
    hyprctl notify 1 5000 "rgb(40a02b)" "Gamemode [ON]"
else
    hyprctl notify 1 5000 "rgb(d20f39)" "Gamemode [OFF]"
    hyprctl reload
    resend_outputs
fi
