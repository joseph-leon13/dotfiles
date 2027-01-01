# Shared Hyprland setup (alongside GNOME) — 3ntropy, chimera and archlinux

Pick **Hyprland** at the GDM login screen (gear icon). GNOME is untouched; log back in to it any time.
The config is Lua (Hyprland 0.57). `hyprland.lua` is shared; `hosts/<host>.lua` is chosen by
hostname (leading `_` stripped):

| Host | Machine | Host-specific |
|---|---|---|
| 3ntropy | ThinkPad T14s 2-in-1 Gen 1 | tablet mode, rotation, on-screen keyboard, pen/touch mapping, math-tutor fullscreen rule |
| chimera | ThinkPad P16v Gen 3 | Intel iGPU drives the session (`AQ_DRM_DEVICES`, Intel card detected at load), NVIDIA left for `prime-run` |
| archlinux | Desktop tower (Ryzen 5 9600X) | NVIDIA RTX 5070 drives the session; hosts Khimaira, so no sleep or lock timer until one is picked in Super+I |

**Install:** `~/dotfiles/hypr/install.sh` prints the `sudo pacman` line for this host (run it
yourself), links hypr/mako/fuzzel/waybar into `~/.config`, and validates. Idempotent.

**Validate after edits:** `Hyprland --verify-config` (this host) or
`HYPR_HOST=chimera Hyprland --verify-config` (another host's file).

**Session plumbing (both hosts):** systemd/D-Bus get the Wayland env (Khimaira and Aether user
services), gnome-keyring secrets, xdg-desktop-portal-hyprland, hyprpolkitagent, mako. Dark theme:
`color-scheme prefer-dark`, `Adwaita-dark`, Qt via the GTK platform theme.
**Look:** nine themes with the Argus and Aether colours: **Khimaira** (black, cyan), **Lavender**
(see-through terminals, bar, Argus and GTK windows such as Files), **Umbra** (near-black with faint maroon and violet, also
see-through), **Ember** (warm black with orange clouds), **Ichor** (green-black with moss and old gold), **Vesper** (slate black with steel blue, dark red and candlelight), **Sanguine** (near-black with blood red clouds), **Space grey** and **Light**. Click the theme icon in the top bar to choose from a popup with a picture of each.
`scripts/khimaira-theme` changes window borders, wallpaper, waybar, fuzzel, mako, lock screen, app
grid, volume popup, kitty, Zed, GTK apps and Aether together. Each laptop keeps its own choice in
`~/.config/khimaira-theme`. Files changes while open (`nautilus/khimaira_theme.py`, needs `nautilus-python`); other GTK apps change when reopened.
Edit colours in `theme/` (written in Khimaira colours; the script maps them to the other themes),
then run `khimaira-theme refresh`. Folders are glowing outlines in the theme's
colours, drawn by `scripts/khimaira-icons`; app icons come from the `papirus-icon-theme` package.
kitty is the terminal and its remote-control settings are untouched (Khimaira rosters use them).

## Keys (Super = Windows key)

Full, illustrated reference: the "Hyprland field guide" artifact (local copy ~/Documents/hyprland-guide.html).

| Keys | Action |
|---|---|
| Super+O | Every workspace and its windows, and typing searches (plain launcher without Aether) |
| Super+Space / Super+A | Aether menu: apps, settings, requests (plain launcher without Aether) / touch-friendly app grid |
| Super+Shift+Space | plain app launcher |
| Super+D / Super+Shift+D · Super+U | talk to Aether / its whole window · watch Aether's own desktop |
| Super+Return · Super+B · Super+E | kitty · default browser · Files |
| Super+Shift+C / Super+Shift+X | Claude Code / Codex in kitty (in `~`) |
| Super+Shift+T | Notebook Tutor (3ntropy: starts backend if needed, opens or focuses it) |
| Super+Q · Super+F · Super+T | close · fullscreen · float/tile |
| Super+C · Super+Shift+P · Super+P · Super+J | centre floating · pin · pseudo-tile · flip split |
| Super+arrows · Alt+Tab / Alt+Shift+Tab | focus by direction · cycle windows |
| Super+Shift+arrows · Super+Ctrl+arrows | move (swap) window · resize (hold to repeat; in a grid it also locks) |
| Super+W · Super+Shift+W | choose a window grid · sort it by name |
| Super+Y · Super+Shift+Y | lock a window in its place, or unlock · unlock all |
| Super+left-drag / right-drag | move / resize with the mouse |
| Super+1…0 / Super+Shift+1…0 | go to / send window to workspace |
| Ctrl+Alt+left / right · with Shift | workspace to the left / right · take the window along |
| Super+Tab / Super+Shift+Tab · Super+scroll | next / previous used workspace (in the teams view: its members) |
| Super+S / Super+Shift+S | scratchpad: show / send window (opens a terminal if empty) |
| Super+G · Super+] / Super+[ | tab group toggle · next / previous tab |
| Super+I | settings menu: Wi-Fi, Bluetooth, sound, power profile, battery, touchpad, appearance |
| Super+K · Super+V | on-screen keyboard · clipboard history |
| Print · Shift+Print · Alt+Print | screenshot: pick an area, screen or window · whole screen · current window (saved to ~/Pictures/Screenshots and copied) |
| Super+L · Super+Shift+R · Super+Shift+E | lock · reload config · log out |
| Ctrl+Alt+Shift+R | record the screen, again to stop (saved to ~/Videos/Screencasts) |
| Super+/ | every key and what it does |
| F7 · F10 · F11 · F12 | displays · play/pause · next track · talk to Aether |
| 3-finger swipe (touchpad) | switch workspace |

Super+/ reads the descriptions in hyprland.lua ("Group: words"), so a key added there shows up by itself.
In the Print picker: V video, D draw on it, T copy the text in it, P pointer, Enter to take it.

**Window grids** (`grids.lua`): the grid icon in the bar or Super+W arranges every workspace as an even
grid, a grid with one larger window, one tall window beside a grid, or columns. Normal tiles are the
default. Locked windows have a gold border and keep their place while the others share the rest. The
grid is kept in `~/.local/state/hypr/grid`; locks last until logout. Test: `lua tests/hypr_grids.lua`.

**Teams** and **Whole team** (`teams.lua`, two of the grids): the team leads side by side on top, and below them one window, a
member of the selected team. Super+scroll (a wheel or two fingers) or Super+Tab shows its next member.
Scrolling sideways (with Shift on a wheel) or Super+left/right selects another team; when there are more
leads than fit, their row scrolls along. Super+up/down goes between lead and member, and Super+Shift+left/right
moves a team. The team comes from the window title: `codex-3 | Room memory`,
`builders-native | Room memory | lead`. The lead of the seat below has the same bright border as the window in use.
Windows without a team come last; without any team it is an even grid.
**Whole team** shows all members below instead of one, in more rows when they would get narrower than 560
pixels. There Super+scroll and Super+Tab go to the next member, and Super+arrows first to the member beside.
For windows whose title names no team, `~/.local/state/hypr/teams` can: the same form, one window a line. It is
read when the view is chosen, and at a reload.

**Displays** (`displays.lua`, `scripts/screens both|mirror|external|laptop|next`): only on machines with a
built-in display. The choice is kept in `~/.local/state/hypr/displays`. Unplugging the external display
always brings the laptop's own back.

## Settings (Super+I, or tap Wi-Fi/volume/battery in the bar)

Per-machine state lives outside dotfiles in `~/.local/state/hypr/` (written only by the menu):
`settings.json` (source of truth), `settings.lua` (a table hyprland.lua reads: touchpad options,
pointer speed, which gestures are on) and `hypridle.conf` (dim/lock/screen-off/sleep timings, with
separate sleep times on battery and plugged in). Touchpad/gesture changes apply via `hyprctl reload`
in laptop mode only (a reload in tablet mode would undo the tablet daemon's rotation).

- Power profile: in the menu (power-profiles-daemon).
- Battery health: UPower's charge limit (75–80% on 3ntropy), switched without root.
- Lid close → suspend is systemd-logind; changing it needs root.
- Gestures (ids in hyprland.lua `gestures`): 3 fingers ←→ workspace, ↑ app grid, ↓ scratchpad;
  4 fingers drag = move window, pinch out = fullscreen, pinch in = float; 3-finger pinch in =
  close (off by default). A 4-finger "swipe" shadows every 4-finger direction, hence the pinches.

## Aether's desktop shell

With `~/dev/khimaira-aether` and `quickshell` installed, Aether's shell draws the bar, menu, notifications and
volume/brightness popups. Without them waybar, fuzzel, mako and swayosd do, from the same config.
Go back for one login: `systemctl --user stop aether-shell`, then start `waybar`, `mako` and `swayosd-server`.
Set everything up with `~/dev/khimaira-aether/deploy/laptop/install.sh`.
The lock screen stays hyprlock.

## Tablet mode — 3ntropy only (`scripts/hypr-tablet`, log: `~/.cache/hypr-tablet.log`)

- Fold → keyboard, touchpad and TrackPoint off; screen auto-rotates with pen + touch input.
- Unfold → inputs back on; rotation locked to normal (same as GNOME).
- Fold switch: `/sys/devices/platform/thinkpad_acpi/hotkey_tablet_mode`. Orientation: `monitor-sensor`.
- If the touchpad ever stays dead after unfolding, `~/fix-touchpad-tablet-mode.sh` still works.

## Look

Modelled on GNOME: the bar is a solid black top bar (workspace dots, centred clock, one status
cluster that opens Settings); windows have 12 px rounding, soft shadows and a faint 1 px focus
outline; fuzzel and mako use Adwaita Sans with dark rounded panels. Noisy system entries (Avahi,
Advanced Network Configuration, ...) are hidden from launchers via NoDisplay overrides in
~/.local/share/applications (machine-local).

## Not included (yet)

- Touchscreen gestures (hyprgrass plugin) — must be compiled against Hyprland; skipped until needed.
- The on-screen keyboard doesn't pop up by itself: enabling squeekboard's auto-show would also turn
  on GNOME's on-screen keyboard. Use the ⌨ button or Super+K.
