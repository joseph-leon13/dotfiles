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

-- How a workspace arranges its windows (Super+W). Global, so that the bar and khimaira-theme reach it.
-- The large window and the grid are kept, the order and the locks last until logout.
grids = dofile(hyprDir .. "/grids.lua").start({
    choicePath = home .. "/.local/state/hypr/grid",
    loginPath  = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr/"
        .. (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "none") .. "/grid",
    teamsPath  = home .. "/.local/state/hypr/teams",
    colours    = theme,
})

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
-- Light or dark comes from the theme through gsettings. Do not set GTK_THEME: newer GTK apps such as
-- Files then ignore the theme's colours. Qt follows GTK (libqgtk3 platform theme).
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
        layout = grids.layout(),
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
        -- Dictation types through a virtual keyboard. Shared states would turn its text into shortcuts
        -- while Super is still held.
        virtualkeyboard = { share_states = 0 },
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

-- Every key says what it does as "Group: words". Super+/ shows them all, and keys with the same words
-- share a line. Keys without words (duplicates and the volume keys) are left out of that list.
local function key(keys, words, action, options)
    options = options or {}
    options.description = words
    return hl.bind(keys, action, options)
end
-- An action of Aether's desktop shell, or a program where that shell is not installed.
local function inShell(name, plain)
    return shell and hl.dsp.global("aether:" .. name) or hl.dsp.exec_cmd(plain)
end

-- Apps
key(mod .. " + Return",     "Apps: Terminal", hl.dsp.exec_cmd(term))
key(mod .. " + SHIFT + C",  "Apps: Claude in a terminal", hl.dsp.exec_cmd(term .. " --title Claude --directory " .. home .. " claude"))
key(mod .. " + SHIFT + X",  "Apps: Codex in a terminal", hl.dsp.exec_cmd(term .. " --title Codex --directory " .. home .. " codex"))
-- One menu for apps, settings and requests. Without Aether's shell it is the plain launcher.
key(mod .. " + Space",      "Apps: Search apps and settings, or ask Aether", inShell("menu", ctx.launcher))
-- Super alone does nothing, so it never gets in the way of a combination.
key(mod .. " + O",          "Apps: See every workspace, or type to search", inShell("overview", ctx.launcher))
hl.on("input.keyboard.key", function(code, _, state)
    if code == 133 or code == 134 then grids.hold(state == 1) end -- left and right Super
end)
key(mod .. " + SHIFT + Space", "Apps: Plain app search", hl.dsp.exec_cmd(ctx.launcher))
key(mod .. " + A",          "Apps: All apps as icons", hl.dsp.exec_cmd(ctx.appGrid))
key(mod .. " + E",          "Apps: Files", hl.dsp.exec_cmd(ctx.fileManager))
-- Default browser from xdg-settings (Firefox on 3ntropy), so each host opens its own default.
key(mod .. " + B",          "Apps: Web browser", hl.dsp.exec_cmd("sh -c 'gtk-launch \"$(xdg-settings get default-web-browser)\"'"))
key(mod .. " + V",          "Apps: Clipboard history", hl.dsp.exec_cmd("cliphist list | fuzzel --dmenu | cliphist decode | wl-copy"))
key(mod .. " + I",          "System: Settings", hl.dsp.exec_cmd(ctx.scripts .. "/hypr-settings"))
key(mod .. " + L",          "System: Lock", hl.dsp.exec_cmd("hyprlock"))
if shell then
    key(mod .. " + M",      "Aether: Dictate into the current app, or stop", hl.dsp.global("aether:dictate"))
    key(mod .. " + slash",  "System: This list", hl.dsp.global("aether:shortcuts"))
end

-- Windows
key(mod .. " + Q",          "Windows: Close", hl.dsp.window.close())
key(mod .. " + F",          "Windows: Full screen", hl.dsp.window.fullscreen())
key(mod .. " + T",          "Windows: Float or tile", hl.dsp.window.float({ action = "toggle" }))
key(mod .. " + P",          "Windows: Own size inside its tile", hl.dsp.window.pseudo())
key(mod .. " + J",          "Windows: Side by side or stacked", hl.dsp.layout("togglesplit"))
local resizeStep = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    key(mod .. " + " .. dir,          "Windows: Select the one beside", function() grids.select(dir) end)
    key(mod .. " + SHIFT + " .. dir,  "Windows: Move", function() grids.move(dir) end)
    key(mod .. " + CTRL + " .. dir,   "Windows: Resize (in a grid it also locks)",
        function() grids.resize(resizeStep[dir][1], resizeStep[dir][2]) end, { repeating = true })
end
if shell then
    key(mod .. " + W",      "Windows: Choose a grid", hl.dsp.global("aether:grids"))
end
key(mod .. " + SHIFT + W",  "Windows: Sort the grid by name", function() grids.tidy() end)
key(mod .. " + Y",          "Windows: Lock in place, or unlock", function() grids.lock() end)
key(mod .. " + SHIFT + Y",  "Windows: Unlock all", function() grids.unlockAll() end)
key(mod .. " + C",          "Windows: Centre a floating window", hl.dsp.window.center({}))
key(mod .. " + SHIFT + P",  "Windows: Keep a floating window on every workspace", hl.dsp.window.pin({}))
-- Alt+Tab cycles windows on this workspace and raises the one it lands on.
key("ALT + Tab",            "Windows: Next", function()
    hl.dispatch(hl.dsp.window.cycle_next({}))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
end)
key("ALT + SHIFT + Tab",    "Windows: Previous", function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
end)
-- Groups: stack windows as tabs in one tile.
key(mod .. " + G",            "Windows: Stack as tabs, or undo", hl.dsp.group.toggle({}))
key(mod .. " + bracketright", "Windows: Next tab", hl.dsp.group.next({}))
key(mod .. " + bracketleft",  "Windows: Previous tab", hl.dsp.group.prev({}))
key(mod .. " + mouse:272",    "Windows: Move with the mouse", hl.dsp.window.drag(),   { mouse = true })
key(mod .. " + mouse:273",    "Windows: Resize with the mouse", hl.dsp.window.resize(), { mouse = true })

-- Session
key(mod .. " + SHIFT + R",  "System: Reload Hyprland", hl.dsp.exec_cmd("hyprctl reload"))
key(mod .. " + SHIFT + E",  "System: Log out", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

-- As in GNOME: the workspace beside this one, also an empty one. With Shift the window comes along.
for _, side in ipairs({ { "left", "r-1" }, { "right", "r+1" } }) do
    key("CTRL + ALT + " .. side[1],         "Workspaces: Left or right", hl.dsp.focus({ workspace = side[2] }))
    key("CTRL + ALT + SHIFT + " .. side[1], "Workspaces: Take the window left or right", hl.dsp.window.move({ workspace = side[2] }))
end
-- Workspaces 1–10
for i = 1, 10 do
    local digit = i % 10
    key(mod .. " + " .. digit,         "Workspaces: Go to 1–10", hl.dsp.focus({ workspace = i }))
    key(mod .. " + SHIFT + " .. digit, "Workspaces: Send the window to 1–10", hl.dsp.window.move({ workspace = i }))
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
    key(mod .. " + D",         "Aether: Talk", inShell("talk", aether .. " --toggle"))   -- over any app
    key(mod .. " + SHIFT + D", "Aether: Open its window", hl.dsp.exec_cmd(aether .. " --toggle"))
    key(mod .. " + U",         "Aether: See its own desktop", hl.dsp.workspace.toggle_special("aether-desktop"))
    hl.on("hyprland.start", function() hl.exec_cmd(aether .. " --hidden") end)
end
-- Gesture and Super+S share one scratchpad. Opening it empty starts a terminal there, so it is
-- never just a dimmed screen.
hl.workspace_rule({ workspace = "special:scratch", on_created_empty = term })
key(mod .. " + S",          "Workspaces: Scratchpad over anything", hl.dsp.workspace.toggle_special("scratch"))
key(mod .. " + SHIFT + S",  "Workspaces: Put the window in the scratchpad", hl.dsp.window.move({ workspace = "special:scratch" }))
-- In the teams view Tab and scrolling go through the teams, elsewhere through the workspaces. A mouse scrolls
-- sideways with Shift. Two fingers on a touchpad come through grids.hold.
local nextSpace, previousSpace = hl.dsp.focus({ workspace = "e+1" }), hl.dsp.focus({ workspace = "e-1" })
key(mod .. " + Tab",         "Workspaces: Next in use (teams view: next member)", function() grids.turn(1, nextSpace) end)
key(mod .. " + SHIFT + Tab", "Workspaces: Previous in use (teams view: previous member)", function() grids.turn(-1, previousSpace) end)
hl.bind(mod .. " + mouse_down",  function() grids.scroll(1, false, nextSpace) end)
hl.bind(mod .. " + mouse_up",    function() grids.scroll(-1, false, previousSpace) end)
hl.bind(mod .. " + mouse_right", function() grids.scroll(1, true) end)
hl.bind(mod .. " + mouse_left",  function() grids.scroll(-1, true) end)
hl.bind(mod .. " + SHIFT + mouse_down", function() grids.scroll(1, true) end)
hl.bind(mod .. " + SHIFT + mouse_up",   function() grids.scroll(-1, true) end)

-- Screenshots, as in GNOME: Print picks an area, the screen or a window; with Shift the screen,
-- with Alt the current window. Newer ThinkPads send their own code for the key.
for i, print in ipairs({ "Print", "XF86SelectiveScreenshot" }) do
    local function shot(keys, words, name, plain)
        key(keys .. print, i == 1 and words or nil, inShell(name, ctx.scripts .. "/screenshot " .. plain))
    end
    shot("",         "Screenshots: Pick an area, screen or window; also record, draw, copy text", "capture", "area")
    shot("SHIFT + ", "Screenshots: Whole screen", "capture-screen", "screen")
    shot("ALT + ",   "Screenshots: Current window", "capture-window", "window")
end
if shell then
    key("CTRL + ALT + SHIFT + R", "Screenshots: Record the screen, or stop", hl.dsp.global("aether:record"))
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
-- The ThinkPad keys without a use of their own here: displays, notifications, two phone keys and the star.
key("XF86Display",     "Function keys: Displays", inShell("screens", ctx.scripts .. "/screens next"))
key("XF86PickupPhone", "Function keys: Play or pause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86LinkPhone", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })   -- newer ThinkPads
key("XF86HangupPhone", "Function keys: Next track", hl.dsp.exec_cmd("playerctl next"), { locked = true })
if shell then
    key("XF86NotificationCenter", "Function keys: Notifications", hl.dsp.global("aether:notices"))
end
if aether then
    key("XF86Favorites", "Function keys: Talk to Aether", inShell("talk", aether .. " --toggle"))
end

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

-- A laptop's own and external displays: displays.lua. A machine without a built-in display skips it.
for n = 0, 9 do
    if exists("/sys/class/drm/card" .. n .. "-eDP-1/status") then
        dofile(hyprDir .. "/displays.lua")(home)
        break
    end
end

-- Touchpad pointer speed from the settings menu (per device, so the TrackPoint keeps its own).
for _, name in ipairs(user.touchpad.devices or {}) do
    hl.device({ name = name, sensitivity = pick(user.touchpad.speed, 0) })
end
