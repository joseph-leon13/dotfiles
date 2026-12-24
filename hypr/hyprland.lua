-- Shared Hyprland 0.57 (Lua) config for the owner's machines, run alongside GNOME (pick the session
-- at the GDM login screen). Machine-specific parts live in hosts/<host>.lua, chosen by hostname:
--   3ntropy — ThinkPad T14s 2-in-1 Gen 1 (tablet mode, rotation, on-screen keyboard)
--   chimera — ThinkPad P16v Gen 3 (Intel iGPU drives the session, NVIDIA for offload)
--   archlinux — desktop tower (NVIDIA drives the session; hosts Khimaira, so it never sleeps)
-- API reference: /usr/share/hypr/stubs/hl.meta.lua. Validate edits: `Hyprland --verify-config`.
-- Test another host's file here: `HYPR_HOST=chimera Hyprland --verify-config`.

local home    = os.getenv("HOME")
local hyprDir = home .. "/.config/hypr"

--- Host name with leading underscores stripped ("_3ntropy" -> "3ntropy"). HYPR_HOST overrides.
local function detectHost()
    local override = os.getenv("HYPR_HOST")
    if override and override ~= "" then return override end
    local file = io.open("/etc/hostname", "r")
    local name = file and file:read("*l") or ""
    if file then file:close() end
    return (name:gsub("^_+", ""):gsub("%s+$", ""))
end

local host = detectHost()

--- Per-machine choices from the settings menu (Super+I): ~/.local/state/hypr/settings.lua returns
--- a plain table. It lives outside dotfiles, so each laptop keeps its own. Missing or broken -> {}.
local function loadTable(path)
    local probe = io.open(path, "r")
    if not probe then return {} end
    probe:close()
    local ok, value = pcall(dofile, path)
    if ok and type(value) == "table" then return value end
    return {}
end

local user = loadTable(home .. "/.local/state/hypr/settings.lua")
user.touchpad = user.touchpad or {}
user.gestures = user.gestures or {}

--- user value if set (including false), else the default.
local function pick(value, default)
    if value == nil then return default end
    return value
end

-- Colours of the current theme, written by scripts/khimaira-theme. Khimaira's own until then.
local theme = loadTable(home .. "/.config/khimaira-theme/hyprland.lua")

local function exists(path)
    local file = io.open(path, "r")
    if file then file:close() end
    return file ~= nil
end

-- Aether, where its voice service is installed: one window that drops over any workspace.
local aetherRoot = home .. "/dev/khimaira-aether"
local aether = exists(aetherRoot .. "/.local/venv/bin/python") and aetherRoot .. "/deploy/laptop/open-aether" or nil
-- Its desktop shell draws the bar, menu, notifications and level popups, and needs only the checkout
-- and quickshell. Without those waybar, fuzzel, mako and swayosd do.
local shell = exists(aetherRoot .. "/deploy/laptop/open-shell") and exists("/usr/bin/quickshell")
    and aetherRoot .. "/deploy/laptop/open-shell" or nil

-- Shared values the host file can use or override.
local ctx = {
    home     = home,
    host     = host,
    scripts  = hyprDir .. "/scripts",
    mod      = "SUPER",
    terminal = "kitty",          -- Khimaira rosters drive kitty windows: keep kitty + remote control
    launcher = "fuzzel",
    appGrid  = "nwg-drawer",
    fileManager = "nautilus",
}

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- ~/.local/bin holds claude and codex; .bashrc adds it for terminals, this adds it session-wide.
hl.env("PATH", home .. "/.local/bin:" .. home .. "/bin:" .. (os.getenv("PATH") or "/usr/bin"))
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("GDK_BACKEND", "wayland,x11")
-- Light or dark follows the theme. Qt follows GTK (libqgtk3 platform theme).
hl.env("GTK_THEME", pick(theme.gtk, "Adwaita:dark"))
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

-------------------
---- AUTOSTART ----
-------------------

-- Session plumbing first, in order: export the session to systemd/D-Bus (Khimaira and Aether user
-- services, portals and squeekboard need it), then the services that depend on it.
local sessionVars = "WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE PATH"
local sessionSetup = table.concat({
    "systemctl --user import-environment " .. sessionVars,
    "dbus-update-activation-environment --systemd " .. sessionVars,
    "gnome-keyring-daemon --start --components=secrets",
    "systemctl --user start xdg-desktop-portal-hyprland hyprpolkitagent",
    hyprDir .. "/scripts/khimaira-theme refresh",   -- light/dark, icons and every app's colours
}, " ; ")

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c '" .. sessionSetup .. "'")
    hl.exec_cmd("hyprpaper")           -- wallpaper: hyprpaper.conf
    if shell then
        hl.exec_cmd(shell)
    else
        hl.exec_cmd("waybar")
        hl.exec_cmd("mako")            -- freedesktop notifications (Khimaira desktop alerts)
        hl.exec_cmd("swayosd-server")
    end
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("blueman-applet")
    -- Idle, lock and sleep timings: per-machine file from the settings menu, else the shipped default,
    -- which suspends. A machine without a battery gets no default: the desktop runs services.
    hl.exec_cmd("sh -c 'f=$HOME/.local/state/hypr/hypridle.conf; if [ -f \"$f\" ]; then exec hypridle -c \"$f\"; elif [ -d /sys/class/power_supply/BAT0 ]; then exec hypridle; fi'")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Colours come from scripts/khimaira-theme (Khimaira, Space grey or Light; the tokens in
-- khimaira-aether apps/display/src/foundation/theme.css). The focused window gets the bright border
-- and the others are slightly dimmed, so focus is obvious at a glance.
hl.config({
    general = {
        gaps_in  = 4,
        gaps_out = 8,
        border_size = 2,
        col = {
            active_border   = pick(theme.active, "rgba(22e3eeff)"),
            inactive_border = pick(theme.inactive, "rgba(1a2027ff)"),
        },
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding = 12,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        dim_inactive = true,
        dim_strength = 0.15,
        shadow = { enabled = true, range = 18, render_power = 3, color = 0x80000000, color_inactive = 0x40000000 },
        blur = { enabled = pick(theme.blur, true), size = 8, passes = 3, vibrancy = 0.17 },
    },

    animations = { enabled = true },

    dwindle = { preserve_split = true },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        background_color = pick(theme.background, 0x000000),   -- shown until hyprpaper draws the wallpaper
    },

    cursor = { hide_on_tablet = false },
})

-- Blur behind the launcher and notifications, like GNOME's overlays.
hl.layer_rule({ name = "blur-launcher",      match = { namespace = "^launcher$" },      blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-notifications", match = { namespace = "^notifications$" }, blur = true, ignore_alpha = 0.3 })

hl.curve("gnome", { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })
hl.curve("fade",  { type = "bezier", points = { {0.33, 1}, {0.68, 1} } })
hl.animation({ leaf = "global",     enabled = true, speed = 6, bezier = "gnome" })
hl.animation({ leaf = "windows",    enabled = true, speed = 4, bezier = "gnome", style = "popin 95%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "fade",  style = "popin 95%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "fade" })
hl.animation({ leaf = "layers",     enabled = true, speed = 3, bezier = "gnome", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "gnome", style = "slide" })

---------------
---- INPUT ----
---------------

-- Same as GNOME: us layout, Ctrl+Alt+Backspace kills the session, tap-to-click, no natural scroll.
hl.config({
    input = {
        kb_layout  = "us",
        kb_options = "terminate:ctrl_alt_bksp",
        follow_mouse = 2,   -- click to select (like GNOME); hover no longer moves focus, scroll still does
        sensitivity = 0,
        touchpad = {
            natural_scroll = pick(user.touchpad.natural_scroll, false),
            tap_to_click   = pick(user.touchpad.tap_to_click, true),
            disable_while_typing = pick(user.touchpad.disable_while_typing, true),
        },
    },
})

-- Touchpad gestures. Each has an id the settings menu (Super+I > Touchpad > Gestures) can switch
-- on or off; `on` is the default. Keep ids stable: saved settings refer to them.
local gestures = {
    { id = "workspace",  on = true,  fingers = 3, direction = "horizontal", action = "workspace" },
    { id = "app-grid",   on = true,  fingers = 3, direction = "up",
      action = function() hl.dispatch(hl.dsp.exec_cmd(ctx.appGrid)) end },
    { id = "scratchpad", on = true,  fingers = 3, direction = "down",       action = "special",
      workspace_name = "scratch" },
    { id = "move",       on = true,  fingers = 4, direction = "swipe",      action = "move" },
    -- A 4-finger "swipe" catches every 4-finger direction, so the others use pinches.
    { id = "fullscreen", on = true,  fingers = 4, direction = "pinchout",   action = "fullscreen" },
    { id = "float",      on = true,  fingers = 4, direction = "pinchin",    action = "float" },
    { id = "close",      on = false, fingers = 3, direction = "pinchin",    action = "close" },
}
-- Workspace swipe direction: false = the way your fingers go (swipe left -> workspace on the left);
-- true = content follows your fingers. Switchable in Super+I > Touchpad & gestures.
-- Touchpad gestures only fire on the touchpad, which is folded away in tablet
-- mode. workspace_swipe_touch adds Hyprland's built-in 3-finger touchscreen
-- swipe so workspaces still switch there.
hl.config({
  gestures = {
    workspace_swipe_invert = pick(user.touchpad.swipe_invert, false),
    workspace_swipe_touch = true,
  },
})

for _, g in ipairs(gestures) do
    if pick(user.gestures[g.id], g.on) then
        hl.gesture({ fingers = g.fingers, direction = g.direction, action = g.action, workspace_name = g.workspace_name })
    end
end

---------------------
---- KEYBINDINGS ----
---------------------

local mod  = ctx.mod
local term = ctx.terminal

-- Apps
hl.bind(mod .. " + Return",     hl.dsp.exec_cmd(term))
hl.bind(mod .. " + SHIFT + C",  hl.dsp.exec_cmd(term .. " --title Claude --directory " .. home .. " claude"))
hl.bind(mod .. " + SHIFT + X",  hl.dsp.exec_cmd(term .. " --title Codex --directory " .. home .. " codex"))
-- One menu for apps, settings and requests. Without Aether's shell it is the plain launcher.
hl.bind(mod .. " + Space",      shell and hl.dsp.global("aether:menu") or hl.dsp.exec_cmd(ctx.launcher))
hl.bind(mod .. " + SHIFT + Space", hl.dsp.exec_cmd(ctx.launcher))
hl.bind(mod .. " + A",          hl.dsp.exec_cmd(ctx.appGrid))
hl.bind(mod .. " + E",          hl.dsp.exec_cmd(ctx.fileManager))
-- Default browser from xdg-settings (Firefox on 3ntropy), so each host opens its own default.
hl.bind(mod .. " + B",          hl.dsp.exec_cmd("sh -c 'gtk-launch \"$(xdg-settings get default-web-browser)\"'"))
hl.bind(mod .. " + V",          hl.dsp.exec_cmd("cliphist list | fuzzel --dmenu | cliphist decode | wl-copy"))
hl.bind(mod .. " + I",          hl.dsp.exec_cmd(ctx.scripts .. "/hypr-settings"))   -- settings menu
hl.bind(mod .. " + L",          hl.dsp.exec_cmd("hyprlock"))

-- Windows
hl.bind(mod .. " + Q",          hl.dsp.window.close())
hl.bind(mod .. " + F",          hl.dsp.window.fullscreen())
hl.bind(mod .. " + T",          hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + P",          hl.dsp.window.pseudo())
hl.bind(mod .. " + J",          hl.dsp.layout("togglesplit"))
hl.bind(mod .. " + left",       hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right",      hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",         hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",       hl.dsp.focus({ direction = "down" }))
-- Move (swap) the focused window, and resize it from the keyboard (hold to repeat).
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }))
end
local resizeStep = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
for dir, delta in pairs(resizeStep) do
    hl.bind(mod .. " + CTRL + " .. dir,
        hl.dsp.window.resize({ x = delta[1], y = delta[2], relative = true }), { repeating = true })
end
hl.bind(mod .. " + C",          hl.dsp.window.center({}))      -- centre a floating window
hl.bind(mod .. " + SHIFT + P",  hl.dsp.window.pin({}))         -- floating window on every workspace
-- Alt+Tab cycles windows on this workspace and raises the one it lands on.
hl.bind("ALT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next({}))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
end)
hl.bind("ALT + SHIFT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
end)
-- Groups: stack windows as tabs in one tile.
hl.bind(mod .. " + G",            hl.dsp.group.toggle({}))
hl.bind(mod .. " + bracketright", hl.dsp.group.next({}))
hl.bind(mod .. " + bracketleft",  hl.dsp.group.prev({}))
hl.bind(mod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Session
hl.bind(mod .. " + SHIFT + R",  hl.dsp.exec_cmd("hyprctl reload"))
hl.bind(mod .. " + SHIFT + E",  hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

-- Workspaces 1–10
for i = 1, 10 do
    local key = i % 10
    hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end
-- Aether waits hidden from login. Its desktop shell (apps/shell there) shows the overlay and the menu.
-- Hiding either one ends listening. A task it is working on carries on.
if aether then
    hl.window_rule({
        name  = "aether-overlay",
        match = { class = "^chrome-127\\.0\\.0\\.1__display_.*" },
        workspace = "special:aether silent",
    })
    -- Aether's own desktop is a window of a second Hyprland. Super+U looks at it. It keeps drawing
    -- while hidden, so Aether can work there without taking the pointer or the keyboard.
    hl.window_rule({
        name  = "aether-desktop",
        match = { class = "aquamarine" },
        workspace = "special:aether-desktop silent",
        no_initial_focus = true,
        render_unfocused = true,
    })
    hl.bind(mod .. " + U",         hl.dsp.workspace.toggle_special("aether-desktop"))
    hl.bind(mod .. " + D",         shell and hl.dsp.global("aether:talk") or hl.dsp.exec_cmd(aether .. " --toggle"))   -- talk over any app
    hl.bind(mod .. " + SHIFT + D", hl.dsp.exec_cmd(aether .. " --toggle"))   -- the whole window
    hl.on("hyprland.start", function() hl.exec_cmd(aether .. " --hidden") end)
end
-- Gesture and Super+S share one scratchpad. Opening it empty starts a terminal there, so it is
-- never just a dimmed screen.
hl.workspace_rule({ workspace = "special:scratch", on_created_empty = term })
hl.bind(mod .. " + S",          hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mod .. " + SHIFT + S",  hl.dsp.window.move({ workspace = "special:scratch" }))
hl.bind(mod .. " + Tab",         hl.dsp.focus({ workspace = "e+1" }))   -- next used workspace
hl.bind(mod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "e-1" }))   -- previous used workspace
-- As in GNOME: the workspace beside this one, also an empty one. With Shift the window comes along.
for dir, beside in pairs({ left = "r-1", right = "r+1" }) do
    hl.bind("CTRL + ALT + " .. dir,         hl.dsp.focus({ workspace = beside }))
    hl.bind("CTRL + ALT + SHIFT + " .. dir, hl.dsp.window.move({ workspace = beside }))
end
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Screenshots, as in GNOME: Print picks an area, the screen or a window; with Shift the screen,
-- with Alt the current window. Newer ThinkPads send their own code for the key.
local function capture(name, plain)
    return shell and hl.dsp.global("aether:" .. name) or hl.dsp.exec_cmd(ctx.scripts .. "/screenshot " .. plain)
end
for _, key in ipairs({ "Print", "XF86SelectiveScreenshot" }) do
    hl.bind(key,             capture("capture", "area"))
    hl.bind("SHIFT + " .. key, capture("capture-screen", "screen"))
    hl.bind("ALT + " .. key,   capture("capture-window", "window"))
end

-- Laptop keys, with on-screen indicators
local locked = { locked = true, repeating = true }
-- Aether's shell shows a popup for any volume change, so there these keys only change it.
local function level(osd, plain) return shell and plain or hl.dsp.exec_cmd("swayosd-client " .. osd) end
local sink, source = "@DEFAULT_AUDIO_SINK@", "@DEFAULT_AUDIO_SOURCE@"
hl.bind("XF86AudioRaiseVolume",  level("--output-volume raise", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 " .. sink .. " 5%+")), locked)
hl.bind("XF86AudioLowerVolume",  level("--output-volume lower", hl.dsp.exec_cmd("wpctl set-volume " .. sink .. " 5%-")), locked)
hl.bind("XF86AudioMute",         level("--output-volume mute-toggle", hl.dsp.exec_cmd("wpctl set-mute " .. sink .. " toggle")), { locked = true })
hl.bind("XF86AudioMicMute",      level("--input-volume mute-toggle", hl.dsp.exec_cmd("wpctl set-mute " .. source .. " toggle")), { locked = true })
hl.bind("XF86MonBrightnessUp",   level("--brightness raise", hl.dsp.global("aether:brighter")), locked)
hl.bind("XF86MonBrightnessDown", level("--brightness lower", hl.dsp.global("aether:dimmer")), locked)
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

hl.window_rule({
    name  = "float-utilities",
    match = { class = "^(pavucontrol|blueman-manager|nm-connection-editor|org\\.gnome\\.Calculator|org\\.gnome\\.seahorse\\.Application)$" },
    float = true,
})

----------------------
---- HOST CONFIG -----
----------------------

-- hosts/<host>.lua returns function(ctx). Monitors live there; this rule is the fallback for any
-- external display on any host.
local hostFile = hyprDir .. "/hosts/" .. host .. ".lua"
local probe = io.open(hostFile, "r")
if probe then
    probe:close()
    dofile(hostFile)(ctx)
else
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
end

-- Touchpad pointer speed from the settings menu (per device, so the TrackPoint keeps its own).
for _, name in ipairs(user.touchpad.devices or {}) do
    hl.device({ name = name, sensitivity = pick(user.touchpad.speed, 0) })
end
