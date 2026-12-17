#!/usr/bin/env bash
# Fn+F9 (it sends Super+P): with one external screen, step through extend -> mirror ->
# external only -> laptop only, like Windows' Project menu. Extend is the automatic layout,
# and a hotplug returns to it (apply-monitor-profile.sh clears the state file). With a mode as
# the argument it applies that mode without a toast (monitor-watch.py, after a config reload).
set -euo pipefail
dir=$(dirname "$0")
state="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/kw-display-mode"
toast() { notify-send -a kw-notify -h string:x-dunst-stack-tag:display "Display" "$1"; }

mapfile -t ext < <(hyprctl -j monitors all | jq -r '.[] | select(.name != "eDP-1") | .name')
if [ "${#ext[@]}" -ne 1 ]; then
    toast "Display modes need exactly one external screen."
    exit 0
fi
e=${ext[0]}
read -r emode escale < <("$dir/ext-mode.sh" "$e")
# Only the TCL TV needs the 4K30-first lighting step (tv-light.sh).
tv=
[[ $emode != "4096x2160@59.94" ]] || tv=1
# hl.monitor merges into the previous rule, so every rule states disabled and mirror.
laptop='hl.monitor({ output = [[eDP-1]], mode = [[2880x1800@120]], position = [[0x0]], scale = 2.0, disabled = false, mirror = "" })'

case "${1:-}" in
    extend | mirror | external | laptop) mode=$1 ;;
    *)
        case "$(cat "$state" 2>/dev/null || echo extend)" in
            extend) mode=mirror ;;
            mirror) mode=external ;;
            external) mode=laptop ;;
            *) mode=extend ;;
        esac ;;
esac

# A screen goes off only once the other is lit: switching off the only lit screen while the
# panel is still powering on leaves both dark (Hyprland's FALLBACK output).
lit() {
    for _ in $(seq 30); do
        hyprctl -j monitors | jq -e --arg n "$1" 'any(.[]; .name == $n)' >/dev/null && return 0
        sleep 0.1
    done
    toast "$1 didn't come on; leaving the other screen on."
    exit 1
}

case $mode in
    extend)
        "$dir/apply-monitor-profile.sh"
        label="Extended" ;;
    mirror)
        hyprctl eval "$laptop
hl.monitor({ output = [[$e]], mode = [[$emode]], position = [[auto]], scale = 1.0, disabled = false, mirror = [[eDP-1]] })" >/dev/null
        [ -z "$tv" ] || "$dir/tv-light.sh" "$e" "$emode" || true
        label="Mirrored" ;;
    external)
        hyprctl eval "hl.monitor({ output = [[$e]], mode = [[$emode]], position = [[0x0]], scale = $escale, disabled = false, mirror = \"\" })
hl.monitor({ output = [[eDP-1]], mode = [[2880x1800@120]], position = [[99999x0]], scale = 2.0, disabled = false, mirror = \"\" })" >/dev/null
        lit "$e"
        if [ -n "$tv" ] && ! "$dir/tv-light.sh" "$e" "$emode"; then
            toast "The TV didn't light; leaving the laptop screen on."
            exit 1
        fi
        hyprctl eval 'hl.monitor({ output = [[eDP-1]], disabled = true })' >/dev/null
        label="External screen only" ;;
    laptop)
        hyprctl eval "$laptop
hl.monitor({ output = [[$e]], mode = [[preferred]], position = [[99999x0]], scale = 1.0, disabled = false, mirror = \"\" })" >/dev/null
        lit eDP-1
        hyprctl eval "hl.monitor({ output = [[$e]], disabled = true })" >/dev/null
        label="Laptop screen only" ;;
esac
echo "$mode" >"$state"
[ -n "${1:-}" ] || toast "$label"

case $mode in
    external) "$dir/sound-follow.sh" external "$e" & ;;
    laptop) "$dir/sound-follow.sh" laptop ;;
esac

# Picking external-only by hand is the couch: Big Picture waits on the TV like a console's home
# screen. Not on restores after a power cut ($1 set), during a game, or over a fullscreen window.
if [ "$mode" = external ] && [ -z "${1:-}" ] && pgrep -x steam >/dev/null && ! pgrep -x reaper >/dev/null &&
    [ "$(hyprctl -j activewindow | jq -r '.fullscreen // 0')" = 0 ]; then
    steam steam://open/bigpicture >/dev/null 2>&1 &
fi
