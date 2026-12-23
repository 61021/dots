-- Hyprland border colors, require()d from hyprland.lua
-- Tokens defined in ~/stuff/constants/colors/palette.md
-- (hypr.conf next to this file is the old hyprlang copy, kept for rollback)

-- Light catching the edge, as on the shell's cards (quickshell components/Rim.qml):
-- bright at the top left corner, weaker at the bottom right, faint between.
-- Ten colors is the most Hyprland draws (more come out as garbage) and it spreads them over
-- the whole window, so the light stays soft to keep it near the corners.
local function rim(from, mid, to)
    return { colors = { from, mid, mid, mid, mid, mid, mid, mid, mid, to }, angle = 45 }
end

return {
    active_border   = rim("rgba(ffffff60)", "rgba(ffffff1a)", "rgba(ffffff48)"), -- the focused window stands out
    inactive_border = rim("rgba(ffffff30)", "rgba(ffffff0f)", "rgba(ffffff24)"),
}
