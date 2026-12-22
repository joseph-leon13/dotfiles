-- Shared Hyprland 0.57 (Lua) config for the owner's laptops, run alongside GNOME (pick the session
-- at the GDM login screen). Machine-specific parts live in hosts/<host>.lua, chosen by hostname:
--   3ntropy — ThinkPad T14s 2-in-1 Gen 1 (tablet mode, rotation, on-screen keyboard)
--   chimera — ThinkPad P16v Gen 3 (Intel iGPU drives the session, NVIDIA for offload)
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
-- Dark everywhere: GTK via Adwaita-dark, Qt follows GTK (libqgtk3 platform theme).
hl.env("GTK_THEME", "Adwaita:dark")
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
    "gsettings set org.gnome.desktop.interface color-scheme prefer-dark",
    "gsettings set org.gnome.desktop.interface gtk-theme Adwaita-dark",
}, " ; ")

hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c '" .. sessionSetup .. "'")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")                -- freedesktop notifications (Khimaira desktop alerts)
    hl.exec_cmd("swayosd-server")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------

-- One Dark accents, matching the kitty/nvim theme in these dotfiles.
hl.config({
    general = {
        gaps_in  = 4,
        gaps_out = 8,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(61afefee)", "rgba(98c379ee)" }, angle = 45 },
            inactive_border = "rgba(3e4452aa)",
        },
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding = 8,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        shadow = { enabled = true, range = 4, render_power = 3, color = 0xee1a1a1a },
        blur = { enabled = true, size = 3, passes = 1, vibrancy = 0.1696 },
    },

    animations = { enabled = true },

    dwindle = { preserve_split = true },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },

    cursor = { hide_on_tablet = false },
})

hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1}, {0.32, 1} } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5}, {0.75, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0}, {0.1, 1} } })
hl.animation({ leaf = "global",     enabled = true, speed = 8,    bezier = "default" })
hl.animation({ leaf = "windows",    enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "almostLinear", style = "popin 87%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",     enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })

---------------
---- INPUT ----
---------------

-- Same as GNOME: us layout, Ctrl+Alt+Backspace kills the session, tap-to-click, no natural scroll.
hl.config({
    input = {
        kb_layout  = "us",
        kb_options = "terminate:ctrl_alt_bksp",
        follow_mouse = 1,
        sensitivity = 0,
        touchpad = {
            natural_scroll = false,
            tap_to_click   = true,
            disable_while_typing = true,
        },
    },
})

-- Touchpad: 3-finger horizontal swipe switches workspaces.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---------------------
---- KEYBINDINGS ----
---------------------

local mod  = ctx.mod
local term = ctx.terminal

-- Apps
hl.bind(mod .. " + Return",     hl.dsp.exec_cmd(term))
hl.bind(mod .. " + SHIFT + C",  hl.dsp.exec_cmd(term .. " --title Claude --directory " .. home .. " claude"))
hl.bind(mod .. " + SHIFT + X",  hl.dsp.exec_cmd(term .. " --title Codex --directory " .. home .. " codex"))
hl.bind(mod .. " + Space",      hl.dsp.exec_cmd(ctx.launcher))
hl.bind(mod .. " + A",          hl.dsp.exec_cmd(ctx.appGrid))
hl.bind(mod .. " + E",          hl.dsp.exec_cmd(ctx.fileManager))
hl.bind(mod .. " + V",          hl.dsp.exec_cmd("cliphist list | fuzzel --dmenu | cliphist decode | wl-copy"))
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
hl.bind(mod .. " + S",          hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mod .. " + SHIFT + S",  hl.dsp.window.move({ workspace = "special:scratch" }))
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Screenshots: region to clipboard / full screen to ~/Pictures
hl.bind("Print",                hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy"))
hl.bind("SHIFT + Print",        hl.dsp.exec_cmd("grim " .. home .. "/Pictures/screenshot-$(date +%Y%m%d-%H%M%S).png"))

-- Laptop keys (with swayosd on-screen indicators)
local locked = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume raise"), locked)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume lower"), locked)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"), locked)
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"), locked)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("swayosd-client --brightness raise"), locked)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("swayosd-client --brightness lower"), locked)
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
