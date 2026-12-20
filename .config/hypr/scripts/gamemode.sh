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
    # The values it changes are kept in Hyprland's Lua state, so "off" puts them back without a
    # `hyprctl reload`: a reload drops the screen layout, and with the TV alone the laptop panel lit
    # and the TV re-synced several times every time a game closed (2026-12-20).
    hyprctl eval '
        kw_gamemode_saved = {
            shadow = hl.get_config("decoration.shadow.enabled"),
            blur = hl.get_config("decoration.blur.enabled"),
            fullscreen_opacity = hl.get_config("decoration.fullscreen_opacity"),
            rounding = hl.get_config("decoration.rounding"),
            gaps_in = hl.get_config("general.gaps_in"),
            gaps_out = hl.get_config("general.gaps_out"),
            border_size = hl.get_config("general.border_size"),
        }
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
    ' >/dev/null
    notify-send -a kw-notify -h string:x-dunst-stack-tag:gamemode -i ~/.config/quickshell/icons/notify/game-controller.svg "Game mode on" "Effects off · Per-game power on supported AC"
else
    notify-send -a kw-notify -h string:x-dunst-stack-tag:gamemode -i ~/.config/quickshell/icons/notify/game-controller.svg "Game mode off"
    if [ "$(hyprctl repl 'return kw_gamemode_saved ~= nil' 2>/dev/null)" = true ]; then
        hyprctl eval '
            local s = kw_gamemode_saved
            hl.config({
                animations = { enabled = true },
                decoration = {
                    shadow = { enabled = s.shadow },
                    blur = { enabled = s.blur },
                    fullscreen_opacity = s.fullscreen_opacity,
                    rounding = s.rounding,
                },
                general = { gaps_in = s.gaps_in, gaps_out = s.gaps_out, border_size = s.border_size },
            })
            kw_gamemode_saved = nil
        ' >/dev/null
    else
        hyprctl reload  # nothing saved (game mode came from before this change): the old way
    fi
fi
