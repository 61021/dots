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
        })
        hl.animation({ leaf = "borderangle", enabled = false })
    ' >/dev/null
    notify-send -a kw-notify -h string:x-dunst-stack-tag:gamemode -i ~/.config/quickshell/icons/notify/game-controller.svg "Game mode on" "Effects off, Performance profile on AC"
else
    notify-send -a kw-notify -h string:x-dunst-stack-tag:gamemode -i ~/.config/quickshell/icons/notify/game-controller.svg "Game mode off"
    hyprctl reload
fi
