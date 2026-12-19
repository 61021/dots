#!/usr/bin/env bash
# Apply a monitor layout based on what's currently connected.
#   0 externals -> laptop only (cafe).
#   1 external  -> laptop on left, external to its right; the apartment TV alone -> TV only, laptop off
#                  (his ask 2026-12-20: "this screen on and the laptop off always", no Fn+F9 needed).
#   2+ externals -> laptop off, externals arranged per WORK_ORDER (work / TV+ext).
# Rules go through `hyprctl eval 'hl.monitor(...)'`: the Lua config manager
# rejects `hyprctl keyword`. Each eval chunk applies as one unit with a single
# prop refresh at the end, so Hyprland never sees an overlapping state.
set -euo pipefail

WORK_ORDER=("HDMI-A-1" "DP-1" "DP-2")

batch=()
# hl.monitor merges into the output's previous rule, so each rule states disabled and mirror:
# otherwise a screen switched off (work mode, Fn+F9) or mirrored stays that way.
push() {
  local extra=""
  # The laptop panel: vivid sRGB at 10 bits (his pick, 2026-12-19). Hyprland's EDID parse
  # misses its BT.2020 flag, so HDR support is stated here: the desktop stays sRGB and
  # render:cm_auto_hdr switches to HDR only while a fullscreen HDR game is up.
  [[ $1 == eDP-1 ]] && extra=', cm = "srgb", bitdepth = 10, supports_wide_color = 1, supports_hdr = 1'
  batch+=("hl.monitor({ output = [[$1]], mode = [[$2]], position = [[$3]], scale = $4, disabled = false, mirror = \"\", vrr = ${5:-1}$extra })")
}

ext() {
  local mode scale
  read -r mode scale < <("$(dirname "$0")/ext-mode.sh" "$1")
  push "$1" "$mode" "$2" "$scale"
  [[ $mode != "4096x2160@59.94" ]] || tv=$1
}

# A new layout ends any Fn+F9 display mode (display-mode.sh).
rm -f "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/kw-display-mode"

mons_json="$(hyprctl -j monitors all)"
mapfile -t externals < <(echo "$mons_json" | jq -r '.[] | select(.name != "eDP-1") | .name')
n=${#externals[@]}

case "$n" in
  0)
    push "eDP-1" "2880x1800@120" "0x0" "2.0"
    ;;
  1)
    push "eDP-1" "2880x1800@120" "0x0" "2.0"
    # Laptop is 2880/2 = 1440 logical wide, so the external sits at x=1440.
    ext "${externals[0]}" "1440x0"
    ;;
  *)
    # Park laptop far to the right so its tracked geometry doesn't collide
    # with the externals' positions; disable it in a follow-up step.
    push "eDP-1" "2880x1800@120" "99999x0" "2.0"
    ordered=()
    for name in "${WORK_ORDER[@]}"; do
      for ext in "${externals[@]}"; do
        [[ "$ext" == "$name" ]] && ordered+=("$ext")
      done
    done
    for ext in $(printf '%s\n' "${externals[@]}" | sort); do
      [[ " ${ordered[*]} " == *" $ext "* ]] || ordered+=("$ext")
    done
    x=0
    for ext in "${ordered[@]}"; do
      ext "$ext" "${x}x0"
      # Advance by the external's actual logical width if known, else 1920.
      w=$(echo "$mons_json" | jq -r --arg n "$ext" '.[] | select(.name==$n) | .width // 1920')
      x=$((x + ${w:-1920}))
    done
    ;;
esac

# Apply all monitor rules in one eval chunk (avoids overlap errors during the swap).
printf -v joined '%s\n' "${batch[@]}"
hyprctl eval "$joined" >/dev/null
[[ -z ${tv:-} ]] || "$(dirname "$0")/tv-light.sh" "$tv" "4096x2160@59.94" || true

# Disable laptop only after externals are safely placed (work/TV+ext mode).
if [[ "$n" -ge 2 ]]; then
  hyprctl eval 'hl.monitor({ output = [[eDP-1]], disabled = true })' >/dev/null
fi

# ── Per-monitor workspaces ────────────────────────────────────────────────
# Distribute 10 workspaces across active monitors so each screen owns its own.
active_mons=()
case "$n" in
  0) active_mons=("eDP-1") ;;
  1) if [[ -n ${tv:-} ]]; then active_mons=("${externals[0]}"); else active_mons=("eDP-1" "${externals[0]}"); fi ;;
  *) active_mons=("${ordered[@]}") ;;
esac

total_ws=10
nmon=${#active_mons[@]}
per=$((total_ws / nmon))
rem=$((total_ws % nmon))

# Moves first (relocate workspaces that already exist elsewhere; pcall'd
# because they may not exist yet), then the rules, same order as the old
# dispatch-then-keyword-batch flow. Workspace rules replace per-workspace,
# so re-applying on every hotplug doesn't stack duplicates.
moves=()
rules=()
firsts=()
ws=1
for idx in "${!active_mons[@]}"; do
  mon="${active_mons[$idx]}"
  count=$per
  [[ $idx -lt $rem ]] && count=$((count + 1))
  first=1
  for ((i = 0; i < count; i++)); do
    moves+=("pcall(function() hl.dispatch(hl.dsp.workspace.move({ workspace = ${ws}, monitor = [[${mon}]] })) end)")
    if [[ $first -eq 1 ]]; then
      firsts+=("$ws")
      rules+=("hl.workspace_rule({ workspace = [[${ws}]], monitor = [[${mon}]], default = true, persistent = true })")
      first=0
    else
      rules+=("hl.workspace_rule({ workspace = [[${ws}]], monitor = [[${mon}]], persistent = true })")
    fi
    ws=$((ws + 1))
  done
done

if [[ ${#rules[@]} -gt 0 ]]; then
  printf -v joined_ws '%s\n' "${moves[@]}" "${rules[@]}"
  hyprctl eval "$joined_ws" >/dev/null
fi

# `default = true` only acts at monitor creation and moves carry "visible" along, so show
# each monitor's first workspace when the set changes (right-to-left: leftmost ends focused).
state="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/kw-monitor-set"
if [[ "$(cat "$state" 2>/dev/null)" != "${active_mons[*]}" ]]; then
  focus=()
  for ((idx = ${#firsts[@]} - 1; idx >= 0; idx--)); do
    focus+=("hl.dispatch(hl.dsp.focus({ workspace = ${firsts[$idx]} }))")
  done
  printf -v joined_focus '%s\n' "${focus[@]}"
  hyprctl eval "$joined_focus" >/dev/null
  printf '%s\n' "${active_mons[*]}" >"$state"
fi

# The TV alone: external only, through display-mode.sh so Fn+F9 still steps on from there and a power cut
# that takes the TV restores it (monitor-watch.py remembers the mode).
if [[ "$n" -eq 1 && -n ${tv:-} ]]; then
  "$(dirname "$0")/display-mode.sh" external || true
fi

# Work-mode (2+ externals) extras: warm up the work GitHub SSH key.
if [[ "$n" -ge 2 ]]; then
  # Backgrounded: where SSH to GitHub is blocked this hangs ~2 min and the watcher drops hotplugs meanwhile.
  ssh -o ConnectTimeout=10 -T git@github.com-work >/dev/null 2>&1 &
fi
