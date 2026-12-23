-- Hyprland border colors, require()d from hyprland.lua
-- Tokens defined in ~/stuff/constants/colors/palette.md
-- (hypr.conf next to this file is the old hyprlang copy, kept for rollback)

-- Light catching the edge, as on the shell's cards (quickshell components/Rim.qml):
-- bright at the top left corner, weaker at the bottom right, faint between.
local function rim(from, mid, to)
    return { colors = { from, mid, mid, mid, mid, mid, mid, mid, to }, angle = 45 }
end

return {
    active_border   = rim("rgba(ffffffb0)", "rgba(ffffff24)", "rgba(ffffff80)"), -- the focused window stands out
    inactive_border = rim("rgba(ffffff50)", "rgba(ffffff0f)", "rgba(ffffff38)"),
}
