# Shared Hyprland setup (alongside GNOME) — 3ntropy and chimera

Pick **Hyprland** at the GDM login screen (gear icon). GNOME is untouched; log back in to it any time.
The config is Lua (Hyprland 0.57). `hyprland.lua` is shared; `hosts/<host>.lua` is chosen by
hostname (leading `_` stripped):

| Host | Machine | Host-specific |
|---|---|---|
| 3ntropy | ThinkPad T14s 2-in-1 Gen 1 | tablet mode, rotation, on-screen keyboard, pen/touch mapping, math-tutor fullscreen rule |
| chimera | ThinkPad P16v Gen 3 | Intel iGPU drives the session (`AQ_DRM_DEVICES`, Intel card detected at load), NVIDIA left for `prime-run` |

**Install:** `~/dotfiles/hypr/install.sh` prints the `sudo pacman` line for this host (run it
yourself), links hypr/mako/fuzzel/waybar into `~/.config`, and validates. Idempotent.

**Validate after edits:** `Hyprland --verify-config` (this host) or
`HYPR_HOST=chimera Hyprland --verify-config` (another host's file).

**Session plumbing (both hosts):** systemd/D-Bus get the Wayland env (Khimaira and Aether user
services), gnome-keyring secrets, xdg-desktop-portal-hyprland, hyprpolkitagent, mako. Dark theme:
`color-scheme prefer-dark`, `Adwaita-dark`, Qt via the GTK platform theme; One Dark accents.
kitty is the terminal and its remote-control settings are untouched (Khimaira rosters use them).

## Keys (Super = Windows key)

| Keys | Action |
|---|---|
| Super+Return | kitty |
| Super+Shift+C / Super+Shift+X | Claude Code / Codex in kitty (in `~`) |
| Super+Space | launcher (fuzzel) · Super+A app grid (touch-friendly) |
| Super+Q | close window · Super+F fullscreen · Super+T float |
| Super+1…0 / Super+Shift+1…0 | go to / move window to workspace |
| Super+S | scratchpad workspace |
| Super+K | on-screen keyboard (also the ⌨ button in the bar) |
| Super+V | clipboard history |
| Super+L | lock · Super+Shift+E log out · Super+Shift+R reload config |
| Print / Shift+Print | region → clipboard / full screen → ~/Pictures |
| 3-finger swipe (touchpad) | switch workspace |

## Tablet mode — 3ntropy only (`scripts/hypr-tablet`, log: `~/.cache/hypr-tablet.log`)

- Fold → keyboard, touchpad and TrackPoint off; screen auto-rotates with pen + touch input.
- Unfold → inputs back on; rotation locked to normal (same as GNOME).
- Fold switch: `/sys/devices/platform/thinkpad_acpi/hotkey_tablet_mode`. Orientation: `monitor-sensor`.
- If the touchpad ever stays dead after unfolding, `~/fix-touchpad-tablet-mode.sh` still works.

## Not included (yet)

- Touchscreen gestures (hyprgrass plugin) — must be compiled against Hyprland; skipped until needed.
- The on-screen keyboard doesn't pop up by itself: enabling squeekboard's auto-show would also turn
  on GNOME's on-screen keyboard. Use the ⌨ button or Super+K.
