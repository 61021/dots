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
hl.monitor({ output = "eDP-1", mode = "2880x1800@120", position = "0x0", scale = 2.0, cm = "srgb", bitdepth = 10, supports_wide_color = 1, supports_hdr = 1 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.0 })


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

    -- Speaker Dolby tuning (presets autoload on the speaker route only)
    hl.exec_cmd("easyeffects --hide-window")
    -- Bluetooth back on if the last session restarted while away mode had it off
    hl.exec_cmd("~/.config/quickshell/scripts/away-mode.sh boot")
    -- The laptop mic's analog gain comes up at +30 dB after a PipeWire start and clips into static;
    -- 0 dB is clean (2026-12-20). Set after PipeWire has opened the card.
    hl.exec_cmd("sleep 6 && amixer -c Generic_1 -q sset Capture 0dB")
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
        -- the scrolling layout adds gaps_in at the sides, so 9 + 9 lines windows up with the bar
        gaps_out    = { top = 18, right = 9, bottom = 18, left = 9 },
        border_size = 1,
        col = {
            active_border   = colors.active_border,
            inactive_border = colors.inactive_border,
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "scrolling",
        snap = { enabled = true },
    },

    decoration = {
        rounding       = 18,
        rounding_power = 2,

        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        -- Soft drop shadow; the 1px border above is lit at two corners (colors/hypr.lua).
        shadow = {
            enabled      = true,
            range        = 44,
            render_power = 3,
            offset       = { 0, 14 },
            color        = "rgba(0000008c)",
        },

        -- On for the shell menus' frosted cards only (layer rules in windowrules.lua);
        -- windows opt out there.
        blur = {
            enabled = true,
            size    = 8,
            passes  = 3,

            vibrancy = 0.1696,
        },
    },

    animations = { enabled = true },

    -- Columns on a sideways strip, niri style: a new window never shrinks the others.
    scrolling = {
        column_width             = 0.5,
        fullscreen_on_one_column = true,
        focus_fit_method         = 1, -- scroll only as far as needed
        wrap_focus               = false, -- Super+Shift+scroll stops at the ends
        explicit_column_widths   = "0.3333333, 0.5, 0.6666667, 0.8002813, 1.0", -- Super+R steps through these; see wide-columns for the digits
    },

    misc = {
        force_default_wallpaper = 0,    -- Set to 0 or 1 to disable the anime mascot wallpapers
        disable_hyprland_logo   = true, -- If true disables the random hyprland logo / anime girl background. :(

        -- If the shell's lock screen crashes, the session stays locked and a restarted shell (or hyprlock) can take over
        allow_session_lock_restore = true,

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

-- Apple-style springs for the liquid glass theme: response 0.3s, damping ratio 0.85 for
-- windows, 1.0 (no overshoot) for workspaces. Springs time themselves and ignore speed.
-- 110ms from 97% read as no animation at all.
hl.curve("snap",     { type = "spring", mass = 1, stiffness = 440, damping = 36 })
hl.curve("closeOut", { type = "bezier", points = { {0.4, 0}, {0.2, 1} } })
hl.animation({ leaf = "windows",          enabled = true, speed = 2,   spring = "snap",     style = "popin 90%" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 2,   spring = "snap",     style = "popin 90%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 1.5, bezier = "closeOut", style = "popin 94%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 2,   spring = "snap" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 1.8, bezier = "md3_decel" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 1.5, bezier = "closeOut" })
hl.animation({ leaf = "border",           enabled = true, speed = 5,  bezier = "default" })
hl.animation({ leaf = "fade",             enabled = true, speed = 1.1, bezier = "md3_decel" })
-- Layers only fade (Khaled, 2026-12-09: "I don't like much travel in my enter or
-- leave animations", "enter should not enter from the center it should enter
-- from the top"). Hyprland 0.57 can't move a layer a few pixels: slide starts at
-- the screen edge and popin scales from the centre. The shell's menus opt out
-- (no_anim in windowrules.lua) and do their own short drop
-- (quickshell/components/PopCard.qml). In 120ms; out 120ms, eased so the fade
-- still shows (Khaled, 2026-12-09, at 160/150ms: "too slow").
hl.curve("layerOut", { type = "bezier", points = { {0.4, 0}, {0.2, 1} } })
hl.animation({ leaf = "layers",           enabled = true, speed = 1.2, bezier = "md3_decel", style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.2, bezier = "layerOut",  style = "fade" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 1.2, bezier = "md3_decel" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 1.2, bezier = "layerOut" })
hl.curve("snapFlat", { type = "spring", mass = 1, stiffness = 440, damping = 42 })
-- A full slide drags the strip's off-screen windows across the next workspace, so fade with a nudge
hl.animation({ leaf = "workspaces",       enabled = true, speed = 1.8, bezier = "md3_decel", style = "slidefade 6%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2,   spring = "snapFlat", style = "slidevert" })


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
-- One swipe is one step: three fingers move one window along the strip, landing where
-- Super+arrows would, four fingers one workspace. The built-in actions follow the fingers, but
-- scroll_move lands by speed (skips windows, springs back) and workspace drags the strip's
-- off-screen windows into view.
local SWIPE_STEP = 60 -- finger travel in px before it moves
local function swipeStep(fingers, step)
    local travel, done = 0, false
    hl.gesture({
        fingers = fingers,
        direction = "horizontal",
        action = {
            start = function() travel, done = 0, false end,
            update = function(e)
                travel = travel + e.delta.x
                if done or math.abs(travel) < SWIPE_STEP then return end
                done = true
                step(travel < 0)
            end,
        },
    })
end
swipeStep(3, function(right)
    local w = hl.get_active_window()
    if w and not w.floating then
        hl.dispatch(hl.dsp.layout(right and "focus r" or "focus l"))
    else
        hl.dispatch(hl.dsp.focus({ direction = right and "right" or "left" }))
    end
end)
swipeStep(4, function(right)
    local ws = hl.get_active_workspace()
    -- one empty workspace at the end is enough
    if right and ws and ws.is_empty then
        local last = true
        for _, o in ipairs(hl.get_workspaces()) do
            if o.id and o.id > ws.id then last = false end
        end
        if last then return end
    end
    hl.dispatch(hl.dsp.focus({ workspace = right and "r+1" or "r-1" }))
end)

-- Example per-device config
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/
hl.device({ name = "epic-mouse-v1", sensitivity = -0.5 })


---------------------
---- KEYBINDINGS ----
---------------------

-- Programs, binds and the ALT+Tab switcher live in their own file.
require("keybinds")


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Window/workspace/layer rules live in their own file.
require("windowrules")
