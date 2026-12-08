-- ─────────────────────────────────────────────────────────────
-- Hyprland config (Lua)
--
-- API stubs for the LSP: /usr/share/hypr/stubs/hl.meta.lua
-- Docs: https://wiki.hypr.land/Configuring/Start/
-- ─────────────────────────────────────────────────────────────

------------------
---- MONITORS ----
------------------

-- Layout is managed by ~/.config/hypr/scripts/apply-monitor-profile.sh via
-- `hyprctl eval 'hl.monitor(...)'` (do not run nwg-displays; it writes
-- hyprlang). Static fallback only: the profile script overrides
-- these on startup and every hotplug. Keeps eDP-1 at the right scale/rate
-- if the watcher ever dies.
hl.monitor({ output = "eDP-1", mode = "2880x1800@120", position = "0x0", scale = 2.0 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.0 })


---------------------
---- MY PROGRAMS ----
---------------------

local terminal = "kitty"
local menu     = "~/.local/bin/kw-sound -v .55 -g 300 completion-rotation & rofi -show drun -show-icons -matching fuzzy -theme $HOME/.config/rofi/launcher.rasi"


-------------------
---- AUTOSTART ----
-------------------

-- Polkit agent starts via its enabled systemd user unit (graphical-session.target)

-- hl.exec_cmd runs through `sh -c` and only fires once at startup
-- (`hyprland.start` is not re-emitted on config reloads).
hl.on("hyprland.start", function()
    -- X11 apps draw at native resolution (zero scaling below); 192 dpi makes Steam and other Xft apps 2x
    hl.exec_cmd("echo 'Xft.dpi: 192' | xrdb -merge")

    -- Wallpaper daemon (awww)
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("sleep 1 && ~/stuff/constants/scripts/wallpaper/restore-wallpaper.sh")

    -- Idle daemon (lock / dpms / suspend per ~/.config/hypr/hypridle.conf)
    hl.exec_cmd("hypridle")

    -- Night-light daemon: starts neutral (6500K); the sidebar eye button toggles 3000K via IPC
    hl.exec_cmd("hyprsunset -t 6500")

    -- Charger plug/unplug sound
    hl.exec_cmd("~/stuff/constants/scripts/battery/charge-sound.sh")

    -- Low battery notifications
    hl.exec_cmd("~/stuff/constants/scripts/battery/low-bat-notification.sh")

    -- Cliphist (text + images), via a hook that skips password-manager copies
    hl.exec_cmd("wl-paste --type text --watch ~/.config/hypr/scripts/cliphist-store.sh")
    hl.exec_cmd("wl-paste --type image --watch ~/.config/hypr/scripts/cliphist-store.sh")
    -- Keep the clipboard alive after the source app exits (regular only: primary breaks GTK selection)
    hl.exec_cmd("wl-clip-persist --clipboard regular")

    -- Cursor
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Ice 24")

    -- Startup chime (kw-sound routes all UI event sounds; Ocean theme w/ freedesktop fallback)
    hl.exec_cmd("sleep 2 && ~/.local/bin/kw-sound desktop-login service-login")

    -- Monitor profile watcher: applies the right layout on startup and on every
    -- monitor add/remove. Also starts the eww daemon and bar via kw-bar-launch.sh.
    hl.exec_cmd("~/.config/hypr/scripts/monitor-watch.py")

    -- Speaker Dolby tuning (presets autoload on the speaker route only)
    hl.exec_cmd("easyeffects --hide-window")
end)


-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

local runtimeDir = os.getenv("XDG_RUNTIME_DIR")
if runtimeDir then
    hl.env("SSH_AUTH_SOCK", runtimeDir .. "/ssh-agent.socket")
end

-- XDG Desktop Portal
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- QT
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

-- Mozilla
hl.env("MOZ_ENABLE_WAYLAND", "1")

-- Set the cursor theme + size for xcursor / hyprcursor
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "24")

-- Ozone
hl.env("OZONE_PLATFORM", "wayland")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")

-- XWayland
-- X11 apps get the panel's real pixels and scale themselves from Xft.dpi (set at start)
hl.config({ xwayland = { force_zero_scaling = true } })


---------------------
---- PERMISSIONS ----
---------------------

-- Permission changes require a Hyprland restart; they are not applied on reload.
hl.permission({ binary = "/usr/(s?bin|local/bin)/hyprlock",   type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(s?bin|local/bin)/hyprpicker", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(s?bin|local/bin)/grim",       type = "screencopy", mode = "allow" })


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Border colors live in ~/stuff/constants/colors/hypr.lua
-- (tokens defined in ~/stuff/constants/colors/palette.md)
local colorsOk, colors = pcall(require, "/home/khaled/stuff/constants/colors/hypr.lua")
if not colorsOk or type(colors) ~= "table" then
    colors = { active_border = "rgba(ffffff0f)", inactive_border = "rgba(ffffff0f)" }
end

hl.config({
    general = {
        gaps_in     = 9,
        gaps_out    = 18,
        border_size = 1,
        col = {
            active_border   = colors.active_border,
            inactive_border = colors.inactive_border,
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "master",
        snap = { enabled = true },
    },

    decoration = {
        rounding       = 16,
        rounding_power = 2,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        -- Soft drop shadow; the 1px border above is a 6% white hairline on every window.
        shadow = {
            enabled      = true,
            range        = 44,
            render_power = 3,
            offset       = { 0, 14 },
            color        = "rgba(0000008c)",
        },

        blur = {
            enabled = false,
            size    = 2,
            passes  = 1,

            vibrancy = 0.1696,
        },
    },

    animations = { enabled = true },

    master = {
        new_status = "slave",
    },

    misc = {
        force_default_wallpaper = 0,    -- Set to 0 or 1 to disable the anime mascot wallpapers
        disable_hyprland_logo   = true, -- If true disables the random hyprland logo / anime girl background. :(

        -- Window swallowing: hide terminal when it spawns a GUI child
        enable_swallow = true,
        swallow_regex  = "^(kitty)$",

        -- VRR where the display supports it (eDP): small power win, no-op on the fixed-rate externals
        vrr = 1,

        animate_mouse_windowdragging = true,
        disable_splash_rendering     = true,
        -- false = attention requests mark the workspace urgent (red pill in
        -- the bar) instead of stealing focus. Flipped from true on 2026-07-14
        -- for the bar's urgent-workspace indicator.
        focus_on_activate = false,
    },

    ecosystem = {
        enforce_permissions = true,
        no_donation_nag     = true,
    },
})

-- Animation curves (same set as the old .conf; speed unit is unchanged: 1 = 100ms)
hl.curve("linear",        { type = "bezier", points = { {0, 0},      {1, 1}       } })
hl.curve("md3_standard",  { type = "bezier", points = { {0.2, 0},    {0, 1}       } })
hl.curve("md3_decel",     { type = "bezier", points = { {0.05, 0.7}, {0.1, 1}     } })
hl.curve("md3_accel",     { type = "bezier", points = { {0.3, 0},    {0.8, 0.15}  } })
hl.curve("overshot",      { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.1}   } })
hl.curve("crazyshot",     { type = "bezier", points = { {0.1, 1.5},  {0.76, 0.92} } })
hl.curve("hyprnostretch", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.0}   } })
hl.curve("fluent_decel",  { type = "bezier", points = { {0.1, 1},    {0, 1}       } })
hl.curve("easeInOutCirc", { type = "bezier", points = { {0.85, 0},   {0.15, 1}    } })
hl.curve("easeOutCirc",   { type = "bezier", points = { {0, 0.55},   {0.45, 1}    } })
hl.curve("easeOutExpo",   { type = "bezier", points = { {0.16, 1},   {0.3, 1}     } })

hl.animation({ leaf = "windows",          enabled = true, speed = 1.1,   bezier = "md3_decel",   style = "popin 97%" })
hl.animation({ leaf = "border",           enabled = true, speed = 5,  bezier = "default" })
hl.animation({ leaf = "fade",             enabled = true, speed = 1.1, bezier = "md3_decel" })
-- Layers (panels, popovers, the launcher, toasts) share one motion: a short drop
-- from above with a fade, and the same back out. Hyprland can only slide a layer
-- from the screen edge, so the curves hide the trip: layerDrop covers 97% of it in
-- the first third of the time while layerShow keeps the layer near-invisible, and
-- on the way out layerHide fades it before layerLift has moved it 2%.
hl.curve("layerDrop", { type = "bezier", points = { {0, 1},   {0, 1}   } })
hl.curve("layerShow", { type = "bezier", points = { {0.5, 0}, {0.6, 1} } })
hl.curve("layerLift", { type = "bezier", points = { {1, 0},   {1, 0}   } })
hl.curve("layerHide", { type = "bezier", points = { {0.2, 1}, {0.4, 1} } })
hl.animation({ leaf = "layers",           enabled = true, speed = 2.0, bezier = "layerDrop", style = "slide top" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.2, bezier = "layerLift", style = "slide top" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 2.0, bezier = "layerShow" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 1.2, bezier = "layerHide" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 1.3, bezier = "easeOutExpo", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 1.1,   bezier = "md3_decel",   style = "slidevert" })


---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout  = "us, ara",
        kb_options = "grp:caps_select",

        follow_mouse = 1,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        repeat_rate = 50,

        touchpad = {
            natural_scroll = false,
            disable_while_typing = false, -- keep touchpad usable while keys are held (kb+touchpad gaming)
        },
    },
})

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Example per-device config
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/
hl.device({ name = "epic-mouse-v1", sensitivity = -0.5 })


---------------------
---- KEYBINDINGS ----
---------------------

-- See https://wiki.hypr.land/Configuring/Basics/Binds/
local mainMod = "ALT"

hl.bind("CTRL + SHIFT + Return", hl.dsp.exec_cmd(terminal), { description = "Open terminal" })
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Close window" })
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("hyprpicker -anqdl"), { description = "Pick a color" })
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("~/.config/hypr/scripts/clipboard-picker.sh"), { description = "Clipboard history" })
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("~/stuff/constants/scripts/wallpaper/pick-wallpaper.sh"), { description = "Pick wallpaper" })
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("~/.config/eww/scripts/kw-wifi.sh"), { description = "Wi-Fi panel" })
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("~/.config/eww/scripts/kw-sidebar-toggle.sh"), { description = "Control center" })
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("~/.config/eww/scripts/kw-calendar.sh"), { description = "Calendar" })
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd("~/.config/eww/scripts/kw-keys.sh"), { description = "Show keybinds" })
hl.bind(mainMod .. " + F1", hl.dsp.exec_cmd("~/.config/hypr/scripts/gamemode.sh"), { description = "Game mode" })
hl.bind(mainMod .. " + G", hl.dsp.window.float({ action = "toggle" }), { description = "Float or tile window" })
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Maximize window" })  -- was `fullscreen, 1`
-- client = 0: the app is told nothing, so a game set to windowed can't undo it
hl.bind(mainMod .. " + SHIFT + F", function()
    local w = hl.get_active_window()
    if not w then return end
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = w.fullscreen == 2 and 0 or 2, client = 0 }))
end, { description = "Fullscreen window" })
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.layout("swapwithmaster"), { description = "Swap with master" })
hl.bind("SUPER + L", hl.dsp.exec_cmd("~/.local/bin/kw-lock"), { description = "Lock screen" })
-- TV mode toggle; also the way OUT while the screen is off (binds still fire under dpms off).
-- Three keys on purpose: it turns the screen off and stops charging.
hl.bind(mainMod .. " + SHIFT + T",
    hl.dsp.exec_cmd("~/.config/eww/scripts/tv-mode.sh toggle; ~/.config/eww/scripts/kw-refresh.sh tv"),
    { locked = true, description = "TV mode on or off" })
-- Away mode: same screen-off rules, so this bind is also the way out.
hl.bind(mainMod .. " + SHIFT + D",
    hl.dsp.exec_cmd("~/.config/eww/scripts/away-mode.sh toggle; ~/.config/eww/scripts/kw-refresh.sh away"),
    { locked = true, description = "Away mode on or off" })

-- Focus / move / resize with mainMod + H/J/K/L
hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }), { description = "Focus left" })
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }), { description = "Focus down" })
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }), { description = "Focus up" })
hl.bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }), { description = "Focus right" })
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }), { description = "Move window left" })
hl.bind(mainMod .. " + SHIFT + J", hl.dsp.window.move({ direction = "down" }), { description = "Move window down" })
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.window.move({ direction = "up" }), { description = "Move window up" })
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }), { description = "Move window right" })
hl.bind(mainMod .. " + CTRL + H", hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true, description = "Make window narrower" })
hl.bind(mainMod .. " + CTRL + J", hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true, description = "Make window taller" })
hl.bind(mainMod .. " + CTRL + K", hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true, description = "Make window shorter" })
hl.bind(mainMod .. " + CTRL + L", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true, description = "Make window wider" })

-- Reload Hyprland config
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("hyprctl reload"), { description = "Reload Hyprland config" })
hl.bind("CTRL + SHIFT + Space", hl.dsp.exec_cmd(menu), { description = "App launcher" })
hl.bind("CTRL + F12", hl.dsp.exec_cmd("hyprshot -m region -o ~/stuff/screenshots --silent && ~/.local/bin/kw-sound camera-shutter"), { description = "Screenshot a region to file" })
-- no toast on any of these (--silent; clipboard-only never has one), so the shutter plays from the bind
hl.bind("CTRL + SHIFT + F12", hl.dsp.exec_cmd("hyprshot -m region --clipboard-only && ~/.local/bin/kw-sound camera-shutter"), { description = "Screenshot a region to clipboard" })
hl.bind("Print",         hl.dsp.exec_cmd("hyprshot -m output -o ~/stuff/screenshots --silent && ~/.local/bin/kw-sound camera-shutter"), { description = "Screenshot the screen" })
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("hyprshot -m window -o ~/stuff/screenshots --silent && ~/.local/bin/kw-sound camera-shutter"), { description = "Screenshot a window" })

-- Alt+Tab cycles windows on the current workspace. The second bind on each
-- key shows the overview strip (it hides itself 1.2s after the last press);
-- it shares the description so the keys sheet lists the pair once.
local overview = hl.dsp.exec_cmd("~/.config/eww/scripts/kw-overview.sh show")
hl.bind("ALT + Tab", hl.dsp.window.cycle_next(), { description = "Next window" })
hl.bind("ALT + Tab", overview, { description = "Next window" })
hl.bind("ALT + SHIFT + Tab", hl.dsp.window.cycle_next({ next = false }), { description = "Previous window" })
hl.bind("ALT + SHIFT + Tab", overview, { description = "Previous window" })

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,            hl.dsp.focus({ workspace = i }), { description = "Go to workspace " .. i })
    hl.bind(mainMod .. " + SHIFT + " .. key,    hl.dsp.window.move({ workspace = i }), { description = "Move window to workspace " .. i })
end

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S",          hl.dsp.workspace.toggle_special("magic"), { description = "Show or hide scratchpad" })
hl.bind(mainMod .. " + SHIFT + S",  hl.dsp.window.move({ workspace = "special:magic" }), { description = "Move window to scratchpad" })

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Next workspace" })
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { description = "Previous workspace" })

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Drag to move window" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Drag to resize window" })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+ && ~/.local/bin/kw-sound -u audio-volume-change"), { locked = true, repeating = true, description = "Volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && ~/.local/bin/kw-sound -u audio-volume-change"),      { locked = true, repeating = true, description = "Volume down" })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && ~/.local/bin/kw-sound -u audio-volume-change"),     { locked = true, repeating = true, description = "Mute speakers" })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle && ~/.local/bin/kw-sound -u audio-volume-change"),   { locked = true, repeating = true, description = "Mute microphone" })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl set 10+"), { locked = true, repeating = true, description = "Brightness up" })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl set 10-"), { locked = true, repeating = true, description = "Brightness down" })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true, description = "Next track" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play or pause" })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true, description = "Play or pause" })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true, description = "Previous track" })
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("~/.local/bin/kw-sound -v 3 -g 250 ~/.local/share/sounds/kw/power-boing.oga"), { locked = true, description = "Power button: boing" })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Window/workspace/layer rules live in their own file.
require("windowrules")
