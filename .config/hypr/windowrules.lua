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
hl.window_rule({
    name  = "smart-gaps-wtv1-border",
    match = { float = false, workspace = "w[tv1]" },
    border_size = 0,
})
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

-- Blur is on only for the eww menus; no window gets it.
hl.window_rule({
    name    = "no-window-blur",
    match   = { class = ".*" },
    no_blur = true,
})

-- ── Screenshot overlays (slurp, hyprpicker) ──────────────────
-- grim fires the instant slurp exits; an animated close leaves the
-- sliding overlay baked into the PNG as a gray band.
hl.layer_rule({
    name    = "screenshot-overlays",
    match   = { namespace = "^(selection|hyprpicker)$" },
    no_anim = true,
})

-- ── eww Quick settings + date menu: GNOME-style menus ────────
-- Same layer as the bar (top). Hyprland renders higher `order` FIRST
-- (= below), so order 1 keeps a menu under the bar. Each menu has an
-- invisible click-outside backdrop below it (order 2) that never animates.
-- The cards are 80% black over a blur. ignore_alpha keeps the clear rest of
-- the surface sharp; at 0.75 the blur also drops the moment a card starts
-- its 160ms fade out, instead of popping off halfway through it.
hl.layer_rule({
    name         = "kw-qs",
    match        = { namespace = "^kw-qs$" },
    order        = 1,
    blur         = true,
    ignore_alpha = 0.75,
})
hl.layer_rule({
    name    = "kw-qs-bg",
    match   = { namespace = "^kw-qs-bg$" },
    order   = 2,
    no_anim = true,
})
hl.layer_rule({
    name         = "kw-dm",
    match        = { namespace = "^kw-dm$" },
    order        = 1,
    blur         = true,
    ignore_alpha = 0.75,
})
hl.layer_rule({
    name    = "kw-dm-bg",
    match   = { namespace = "^kw-dm-bg$" },
    order   = 2,
    no_anim = true,
})
-- ── eww keys sheet (Super+/) ───────────────────────────────
-- It takes the shared layer motion. Its dimmed backdrop only fades:
-- a full-screen dim must not slide.
hl.layer_rule({
    name      = "kw-keys-bg",
    match     = { namespace = "^kw-keys-bg$" },
    order     = 2,
    animation = "fade",
})
-- The Wi-Fi password dialog (kw-wifi-pw) has no rule: default order 0 keeps
-- it above Quick settings.
