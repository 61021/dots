-- ─────────────────────────────────────────────────────────────
-- Keybindings (required from hyprland.lua)
-- Docs: https://wiki.hypr.land/Configuring/Basics/Binds/
--
-- Every bind carries a description: the keys sheet (Super+/) reads them.
-- ─────────────────────────────────────────────────────────────

---------------------
---- MY PROGRAMS ----
---------------------

local terminal = "kitty"


---------------------
---- KEYBINDINGS ----
---------------------

-- See https://wiki.hypr.land/Configuring/Basics/Binds/
-- Super is the main modifier, Windows style; ALT stays free for apps except ALT+Tab.
local mainMod = "SUPER"

-- Open
hl.bind(mainMod .. " + Space",  hl.dsp.global("kw:launcher"), { description = "App launcher" })
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Open terminal" })
-- The pre-Super keys stay too (Khaled, 2026-12-09). Ctrl+Shift+Return shadows kitty's own new-window key.
hl.bind("CTRL + SHIFT + Space",  hl.dsp.global("kw:launcher"), { description = "App launcher" })
hl.bind("CTRL + SHIFT + Return", hl.dsp.exec_cmd(terminal), { description = "Open terminal" })
-- A lone tap of Super opens it too, like Start; Hyprland drops the release after any combo.
-- Through the shell's IPC: a release bind only sends a global shortcut's release.
hl.bind("SUPER + Super_L", hl.dsp.exec_cmd("~/.config/quickshell/scripts/kw toggle run"), { release = true, description = "App launcher" })
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd("gtk-launch file-manager"), { description = "File manager" })
-- The shell's menus open through its global shortcuts (shell.qml), with no process in between.
hl.bind(mainMod .. " + A",      hl.dsp.global("kw:quicksettings"), { description = "Quick settings" })
hl.bind(mainMod .. " + I",      hl.dsp.global("kw:settings"), { description = "Settings" })
-- Dictation: hold Super+D, speak, let go (kw-dictate). The release ignores modifiers so letting go of Super
-- first still stops it; kw-dictate waits for Super to come up before typing.
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("~/.local/bin/kw-dictate start"), { description = "Dictate (hold)", dont_inhibit = true })
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd("~/.local/bin/kw-dictate stop"), { release = true, ignore_mods = true, non_consuming = true, dont_inhibit = true, description = "Dictate (hold)" })
hl.bind(mainMod .. " + SHIFT + G", hl.dsp.global("kw:overlay"), { description = "Game overlay" })
hl.bind(mainMod .. " + C",      hl.dsp.global("kw:datemenu"), { description = "Calendar and notifications" })
hl.bind(mainMod .. " + N",      hl.dsp.global("kw:wifi"), { description = "Wi-Fi menu" })
hl.bind(mainMod .. " + B",      hl.dsp.global("kw:bluetooth"), { description = "Bluetooth menu" })
hl.bind(mainMod .. " + V",      hl.dsp.exec_cmd("~/.config/hypr/scripts/clipboard-picker.sh"), { description = "Clipboard history" })
hl.bind(mainMod .. " + W",      hl.dsp.exec_cmd("~/stuff/constants/scripts/wallpaper/pick-wallpaper.sh"), { description = "Pick wallpaper" })
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("hyprpicker -anqdl"), { description = "Pick a color" })
-- Fn+F9 sends Super+P, the Windows display switcher key
hl.bind(mainMod .. " + P",      hl.dsp.exec_cmd("~/.config/hypr/scripts/display-mode.sh"), { dont_inhibit = true, description = "Display mode" })
hl.bind(mainMod .. " + slash",  hl.dsp.global("kw:keys"), { description = "Show keybinds" })

-- Copilot key: the firmware sends Super+Shift+F23 (xkb keycode 201). Focuses Claude,
-- starts it when it is closed, and jumps back to the last window when Claude has focus.
local claudeClass = "com.anthropic.Claude"
hl.bind("SUPER + SHIFT + code:201", function()
    local active = hl.get_active_window()
    if active and active.class == claudeClass then
        hl.dispatch(hl.dsp.focus({ urgent_or_last = true }))
    elseif #hl.get_windows({ class = claudeClass }) > 0 then
        hl.dispatch(hl.dsp.focus({ window = "class:^(" .. claudeClass .. ")$" }))
    else
        hl.exec_cmd("claude-desktop")
    end
end, { description = "Claude (Copilot key)" })

-- G14 top-row keys, each doing what its label says (captured 2026-12-09):
-- ROG (M4, XF86Launch1) opens Quick settings as Armoury Crate would, Shift+ROG is
-- game mode; the fan key (Fn+F5, XF86Launch4) steps the power profile through ppd (asusd
-- follows it), which asusd resets to its AC/battery default on the next plug event.
hl.bind("XF86Launch1", hl.dsp.global("kw:quicksettings"), { description = "Quick settings" })
hl.bind("SHIFT + XF86Launch1", hl.dsp.exec_cmd("~/.config/hypr/scripts/gamemode.sh"), { description = "Game mode" })
hl.bind("XF86Launch4", hl.dsp.exec_cmd("~/.config/quickshell/scripts/power-profile.sh"), { description = "Next power profile" })
-- Aura (Fn+F4, XF86Launch3) steps the keyboard through these colours; red is kept for kw-slash's
-- danger flash, which restores the colour in the state file. asusd keeps it across reboots.
local KBD_COLOURS = { "ffffff", "ffb300", "00d492", "00e5ff", "2979ff", "7c4dff", "ff00ff" } -- white, amber, green, cyan, blue, violet, magenta
local KBD_STATE = os.getenv("HOME") .. "/.local/state/kw-kbd-colour"
hl.bind("XF86Launch3", function()
    local f = io.open(KBD_STATE, "r")
    local cur = f and f:read("l")
    if f then f:close() end
    local i = 1
    for k, c in ipairs(KBD_COLOURS) do
        if c == cur then i = k % #KBD_COLOURS + 1 end
    end
    f = io.open(KBD_STATE, "w")
    if f then
        f:write(KBD_COLOURS[i], "\n")
        f:close()
    end
    hl.exec_cmd("asusctl aura effect static -c " .. KBD_COLOURS[i])
end, { description = "Next keyboard color" })

-- Windows
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Close window" })
hl.bind("ALT + Q", hl.dsp.window.close(), { description = "Close window" })
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.kill(), { dont_inhibit = true, description = "Force close a frozen window" })
hl.bind("ALT + SHIFT + Q", hl.dsp.window.kill(), { dont_inhibit = true, description = "Force close a frozen window" })
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Maximize window" })
-- client = 0: the app is told nothing, so a game set to windowed can't undo it
hl.bind(mainMod .. " + SHIFT + F", function()
    local w = hl.get_active_window()
    if not w then return end
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = w.fullscreen == 2 and 0 or 2, client = 0 }))
end, { description = "Fullscreen window" })
hl.bind(mainMod .. " + G", hl.dsp.window.float({ action = "toggle" }), { description = "Float or tile window" })

-- Columns of the scrolling layout
hl.bind(mainMod .. " + R",      hl.dsp.layout("colresize +conf"), { description = "Next column width" })
hl.bind(mainMod .. " + M",      hl.dsp.layout("center"), { description = "Center column" })
hl.bind(mainMod .. " + comma",  hl.dsp.layout("consume_or_expel prev"), { description = "Stack or unstack left" })
hl.bind(mainMod .. " + period", hl.dsp.layout("consume_or_expel next"), { description = "Stack or unstack right" })
hl.bind(mainMod .. " + SHIFT + mouse_down", hl.dsp.layout("move +col"), { description = "Scroll to next column" })
hl.bind(mainMod .. " + SHIFT + mouse_up",   hl.dsp.layout("move -col"), { description = "Scroll to previous column" })

-- Focus / move / resize with the arrows (Super+L is the lock, as on Windows)
-- A plain sideways move would stack the window into the next column, so left and right swap
-- whole columns; past the last column it is a plain move, which goes to the next screen.
local function moveSideways(dir)
    local w = hl.get_active_window()
    if not w then return end
    if not w.floating then
        for _, o in ipairs(hl.get_windows({ workspace = w.workspace, floating = false, mapped = true })) do
            if (dir == "left" and o.at.x < w.at.x) or (dir == "right" and o.at.x > w.at.x) then
                hl.dispatch(hl.dsp.layout("swapcol " .. dir:sub(1, 1)))
                return
            end
        end
    end
    hl.dispatch(hl.dsp.window.move({ direction = dir }))
end
for _, dir in ipairs({ "left", "down", "up", "right" }) do
    local move = hl.dsp.window.move({ direction = dir })
    if dir == "left" or dir == "right" then move = function() moveSideways(dir) end end
    hl.bind(mainMod .. " + " .. dir,           hl.dsp.focus({ direction = dir }), { description = "Focus " .. dir })
    hl.bind(mainMod .. " + SHIFT + " .. dir,   move, { description = "Move window " .. dir })
end
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true, description = "Make window narrower" })
hl.bind(mainMod .. " + CTRL + down",  hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true, description = "Make window taller" })
hl.bind(mainMod .. " + CTRL + up",    hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true, description = "Make window shorter" })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true, description = "Make window wider" })

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Drag to move window" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Drag to resize window" })

-- Alt+Tab, Windows style: windows across every workspace in most-recently-used
-- order. A tap goes to the last window; holding Alt and pressing Tab again walks
-- further back on the list taken at the first press. The list holds addresses, not
-- window handles: a handle of a closed window reads as nil. A 50ms poll of the Alt
-- keys ends the hold, since a release bind can miss and leave a stale list behind.
local altTab = nil
local altWatch
altWatch = hl.timer(function()
    if not (hl.is_key_down("Alt_L") or hl.is_key_down("Alt_R")) then
        altTab = nil
        altWatch:set_enabled(false)
    end
end, { timeout = 50, type = "repeat" })
altWatch:set_enabled(false)

local function switchWindow(step)
    local alive, list = {}, {}
    for _, w in ipairs(hl.get_windows({ mapped = true })) do
        if not w.hidden and w.address then
            alive[w.address] = true
            list[#list + 1] = { address = w.address, order = w.focus_history_id }
        end
    end
    if not altTab then
        table.sort(list, function(x, y) return x.order < y.order end)
        altTab = { addrs = {}, i = 0 }
        for k, w in ipairs(list) do altTab.addrs[k] = w.address end
        altWatch:set_enabled(true)
    end
    -- windows closed mid-hold drop out; the index keeps pointing at the same neighbour
    for k = #altTab.addrs, 1, -1 do
        if not alive[altTab.addrs[k]] then
            table.remove(altTab.addrs, k)
            if k - 1 <= altTab.i then altTab.i = altTab.i - 1 end
        end
    end
    local n = #altTab.addrs
    if n < 2 then return end
    altTab.i = (altTab.i + step) % n
    hl.dispatch(hl.dsp.focus({ window = "address:" .. altTab.addrs[altTab.i + 1] }))
end
hl.bind("ALT + Tab", function() switchWindow(1) end, { description = "Next window" })
hl.bind("ALT + SHIFT + Tab", function() switchWindow(-1) end, { description = "Previous window" })

-- Workspaces: Super+[0-9] goes there, Super+Shift+[0-9] sends the window
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }), { description = "Go to workspace " .. i })
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), { description = "Move window to workspace " .. i })
    -- ALT works as well, as it did before Super (Firefox's ALT+1-9 tab keys stay shadowed)
    hl.bind("ALT + " .. key,                 hl.dsp.focus({ workspace = i }), { description = "Go to workspace " .. i })
    hl.bind("ALT + SHIFT + " .. key,         hl.dsp.window.move({ workspace = i }), { description = "Move window to workspace " .. i })
end
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Next workspace" })
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Previous workspace" })
hl.bind(mainMod .. " + S",          hl.dsp.workspace.toggle_special("magic"), { description = "Show or hide scratchpad" })
hl.bind(mainMod .. " + CTRL + S",   hl.dsp.window.move({ workspace = "special:magic" }), { description = "Move window to scratchpad" })

-- Screen. Super+Shift+S is Windows' snip shortcut, which the F6 key also sends.
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.global("kw:shot"), { description = "Screenshot" })
-- Pick a window or region on a frozen screen and draw on it (the shell, ~/.config/quickshell/shot). Quick skips the drawing.
-- Every shot goes to the clipboard and ~/stuff/screenshots; no toast, the shutter sound is the feedback.
hl.bind("CTRL + F12",    hl.dsp.global("kw:shotquick"), { description = "Quick screenshot" })
-- The G14 has no Print key. Its snip key (Fn+F6) sends Super+Shift+S, so modifiers on it pick
-- the other shots: Ctrl+Fn+F6 quick, Alt+Fn+F6 the screen, Ctrl+Alt+Fn+F6 quick as well.
-- Print and Shift+Print below stay for external keyboards.
hl.bind("CTRL + SUPER + SHIFT + S",       hl.dsp.global("kw:shotquick"), { description = "Quick screenshot" })
hl.bind("ALT + SUPER + SHIFT + S",        hl.dsp.exec_cmd("~/.local/bin/kw-shot screen"), { description = "Screenshot the screen" })
hl.bind("CTRL + ALT + SUPER + SHIFT + S", hl.dsp.global("kw:shotquick"), { description = "Quick screenshot" })
hl.bind("Print",         hl.dsp.exec_cmd("~/.local/bin/kw-shot screen"), { description = "Screenshot the screen" })
hl.bind("SHIFT + Print", hl.dsp.global("kw:shotquick"), { description = "Quick screenshot" })
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("~/.local/bin/kw-lock"), { description = "Lock screen" })
-- The Sleep key (Fn+F11 on the G14) locks: logind ignores it (/etc/systemd/logind.conf.d/20-sleep-key.conf),
-- so a stray press never suspends the laptop.
hl.bind("XF86Sleep", hl.dsp.exec_cmd("~/.local/bin/kw-lock"), { description = "Lock screen" })
-- Touchpad key (Fn+F10): off and on again; a config reload turns it back on.
local touchpadOn = true
hl.bind("XF86TouchpadToggle", function()
    touchpadOn = not touchpadOn
    hl.device({ name = "asce1206:00-04f3:3315-touchpad", enabled = touchpadOn })
    hl.exec_cmd("notify-send -a kw-notify -h string:x-dunst-stack-tag:touchpad \"Touchpad " .. (touchpadOn and "on" or "off") .. "\"")
end, { description = "Touchpad on or off" })
hl.bind(mainMod .. " + F1", hl.dsp.exec_cmd("~/.config/hypr/scripts/gamemode.sh"), { description = "Game mode" })
-- TV mode toggle; also the way OUT while the screen is off (binds still fire under dpms off).
-- Three keys on purpose: it turns the screen off and stops charging.
hl.bind(mainMod .. " + SHIFT + T",
    hl.dsp.exec_cmd("~/.config/quickshell/scripts/tv-mode.sh toggle; ~/.config/quickshell/scripts/kw refresh tv"),
    { locked = true, description = "TV mode on or off" })
-- Away mode: same screen-off rules, so this bind is also the way out.
hl.bind(mainMod .. " + SHIFT + D",
    hl.dsp.exec_cmd("~/.config/quickshell/scripts/away-mode.sh toggle"),
    { locked = true, description = "Away mode on or off" })
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("hyprctl reload"), { description = "Reload Hyprland config" })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+ && ~/.local/bin/kw-volume-sound"), { locked = true, repeating = true, description = "Volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && ~/.local/bin/kw-volume-sound"),      { locked = true, repeating = true, description = "Volume down" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && ~/.local/bin/kw-volume-sound"),     { locked = true, repeating = true, description = "Mute speakers" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle && ~/.local/bin/kw-volume-sound source"),   { locked = true, repeating = true, description = "Mute microphone" })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("~/.config/quickshell/scripts/brightness.sh step 5"), { locked = true, repeating = true, description = "Brightness up" })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("~/.config/quickshell/scripts/brightness.sh step -5"), { locked = true, repeating = true, description = "Brightness down" })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "Next track" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play or pause" })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play or pause" })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "Previous track" })
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("~/.local/bin/kw-sound -v 3 -g 250 ~/.local/share/sounds/kw/power-boing.oga"), { locked = true, description = "Power button: boing" })
