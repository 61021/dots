-- ─────────────────────────────────────────────────────────────
-- Window, layer & workspace rules (required from hyprland.lua)
-- Docs: https://wiki.hypr.land/Configuring/Basics/Window-Rules/
--
-- All rules are named: named rules are updated in-place on reload
-- instead of duplicated, and can be toggled via their handles.
-- ─────────────────────────────────────────────────────────────

-- ── "Smart gaps": no gaps/border when only one tiled window ─
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "smart-gaps-wtv1-border",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
-- })
-- hl.window_rule({
--     name  = "smart-gaps-wtv1-rounding",
--     match = { float = false, workspace = "w[tv1]" },
--     rounding = 0,
-- })
hl.window_rule({
    name  = "smart-gaps-f1-border",
    match = { float = false, workspace = "f[1]" },
    border_size = 0,
})
hl.window_rule({
    name  = "smart-gaps-f1-rounding",
    match = { float = false, workspace = "f[1]" },
    rounding = 0,
})

-- Ignore maximize requests from apps (recommended)
hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix focus issue with empty XWayland windows
hl.window_rule({
    name  = "xwayland-empty-no-focus",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Half a column is too narrow for these on the 14" panel. Widths must be whole pixels of the
-- 1422px strip (0.667 is not), or the width flickers by 1px in a swipe.
hl.window_rule({
    name  = "wide-columns",
    match = { class = "^com\\.anthropic\\.Claude$" },
    scrolling_width = 2 / 3,
})
hl.window_rule({
    name  = "firefox-column",
    match = { class = "^firefox$" },
    scrolling_width = 853 / 1422,
})

-- ── Floating helpers ─────────────────────────────────────────
hl.window_rule({ name = "float-pavucontrol", match = { class = "^(pavucontrol)$" },          float = true })
hl.window_rule({ name = "float-blueman",     match = { class = "^(blueman-manager)$" },      float = true })
hl.window_rule({ name = "float-nm-editor",   match = { class = "^(nm-connection-editor)$" }, float = true })
hl.window_rule({ name = "float-qalculate",   match = { class = "^(qalculate-gtk)$" },        float = true })

hl.window_rule({
    name   = "float-nwg-look",
    match  = { class = "^(nwg-look)$" },
    float  = true,
    size   = {700, 600},
    center = true,
})

-- Generic floating kitty (used by bar buttons, e.g. nmtui)
hl.window_rule({
    name   = "float-dotfiles-floating",
    match  = { class = "^(dotfiles-floating)$" },
    float  = true,
    size   = {720, 520},
    center = true,
})

-- feh: float at its own --geometry size (set in .config/feh/themes)
hl.window_rule({
    name   = "float-feh",
    match  = { class = "^(feh)$" },
    float  = true,
    center = true,
})

-- ── Picture-in-Picture ───────────────────────────────────────
-- (was `move 69.5% 4%`; percentages are now monitor expressions)
hl.window_rule({
    name  = "pip",
    match = { title = "^(Picture-in-Picture)$" },
    float = true,
    pin   = true,
    move  = {"monitor_w * 0.695", "monitor_h * 0.04"},
})

-- ── File pickers (xdg-desktop-portal-gtk) ────────────────────
hl.window_rule({
    name   = "float-portal-gtk",
    match  = { class = "^(xdg-desktop-portal-gtk)$" },
    float  = true,
    center = true,
})

-- Blur is on only for the shell menus; no window gets it.
hl.window_rule({
    name    = "no-window-blur",
    match   = { class = ".*" },
    no_blur = true,
})

-- ── Screenshot overlay (the shell's) and hyprpicker ──────────
-- The overlay is a still of the screen: any slide or fade of it would show.
hl.layer_rule({
    name    = "screenshot-overlays",
    match   = { namespace = "^(kw-shot|hyprpicker)$" },
    no_anim = true,
})

-- ── Shell menus (Quickshell, ~/.config/quickshell) ───────────
-- Quick settings and the date menu share one surface under the bar and
-- animate inside it, so Hyprland's own layer animation is off for it.
-- The cards are 80% black over a blur. ignore_alpha keeps the clear rest of
-- the surface sharp; at 0.75 the blur also drops the moment a card starts
-- its fade out, instead of popping off halfway through it.
hl.layer_rule({
    name         = "kw-menu",
    match        = { namespace = "^kw-menu$" },
    blur         = true,
    ignore_alpha = 0.75,
    no_anim      = true,
})
-- The keys sheet (Super+/) dims the whole screen and fades itself.
hl.layer_rule({
    name    = "kw-sheet",
    match   = { namespace = "^kw-sheet$" },
    no_anim = true,
})
-- The password prompt dims the screen and fades itself; only its card blurs.
hl.layer_rule({
    name         = "kw-auth",
    match        = { namespace = "^kw-auth$" },
    blur         = true,
    ignore_alpha = 0.75,
    no_anim      = true,
})
-- Notification banners: each one drops in and lifts out by itself.
hl.layer_rule({
    name    = "kw-toasts",
    match   = { namespace = "^kw-toasts$" },
    no_anim = true,
})

-- Steam's notification popups are windows of their own; he wants none of them on screen
-- ("I don't want steam notifications at all"), and each one widened the bar's workspace pill.
-- The hidden special workspace swallows them; the bar skips special workspaces.
hl.window_rule({
    name  = "steam-toasts-hidden",
    match = { class = "^steam$", title = "^notificationtoasts_.*" },
    workspace = "special:steam-toasts silent",
    no_initial_focus = true,
    no_anim = true,
})
