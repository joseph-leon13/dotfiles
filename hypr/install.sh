#!/usr/bin/env bash
# Set up the shared Hyprland session (alongside GNOME) on 3ntropy, chimera or archlinux.
#   1. Prints the `sudo pacman` line for this host. It never runs sudo: the owner runs that line.
#   2. Links hypr, mako, fuzzel and waybar into ~/.config (idempotent; existing real dirs are
#      backed up to <dir>.bak once).
#   3. Writes the current theme's files into ~/.config/khimaira-theme and links GTK, Zed, the app
#      grid and the volume popup to them.
#   4. Validates the config with `Hyprland --verify-config` if Hyprland is installed.
# Usage: ~/dotfiles/hypr/install.sh            (auto-detects host)
#        HYPR_HOST=chimera ~/dotfiles/hypr/install.sh
#        ~/dotfiles/hypr/install.sh --packages  (only prints the package names, for other scripts)
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HOST="${HYPR_HOST:-$(sed 's/^_*//' /etc/hostname)}"

SHARED_PACKAGES=(
    hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk hyprpolkitagent hyprlock hypridle hyprpaper
    waybar fuzzel nwg-drawer mako swayosd network-manager-applet blueman pavucontrol nwg-look power-profiles-daemon
    wl-clipboard wtype cliphist grim slurp imagemagick xdg-user-dirs wf-recorder satty tesseract tesseract-data-eng brightnessctl playerctl
    qt5-wayland qt6-wayland hyprland-qt-support
    nautilus nautilus-python zenity libnotify gnome-keyring libsecret seahorse kitty ttf-jetbrains-mono-nerd cantarell-fonts papirus-icon-theme
)
case "$HOST" in
    3ntropy) HOST_PACKAGES=(squeekboard iio-sensor-proxy python) ;;   # tablet mode + rotation
    chimera) HOST_PACKAGES=(nvidia-prime) ;;                          # prime-run for NVIDIA offload
    archlinux) HOST_PACKAGES=(libva-nvidia-driver egl-wayland) ;;     # desktop: NVIDIA drives the session
    *)       HOST_PACKAGES=(); echo "note: no hosts/$HOST.lua — shared config only" >&2 ;;
esac

if [ "${1:-}" = "--packages" ]; then
    echo "${SHARED_PACKAGES[*]} ${HOST_PACKAGES[*]}"
    exit 0
fi

echo "==> Host: $HOST"
echo "==> Install packages (run this yourself; it needs your password):"
echo
echo "    sudo pacman -S --needed ${SHARED_PACKAGES[*]} ${HOST_PACKAGES[*]}"
echo

link() {
    local src="$DOTFILES_DIR/$1" dest="$HOME/.config/$1"
    if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
        echo "    ok      $dest"
        return
    fi
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        mv "$dest" "$dest.bak"
        echo "    backup  $dest -> $dest.bak"
    fi
    mkdir -p "$HOME/.config"
    ln -sfn "$src" "$dest"
    echo "    linked  $dest -> $src"
}

echo "==> Linking configs"
for dir in hypr mako fuzzel waybar; do link "$dir"; done
# Files changes its colours with the theme while it is open, and sends files to your other computers
# (needs nautilus-python).
mkdir -p "$HOME/.local/share/nautilus-python/extensions"
for extension in khimaira_theme tailscale_send; do
    ln -sfn "$DOTFILES_DIR/hypr/nautilus/$extension.py" "$HOME/.local/share/nautilus-python/extensions/$extension.py"
done
chmod +x "$DOTFILES_DIR/hypr/scripts/"*
"$DOTFILES_DIR/hypr/scripts/khimaira-icons" || true
echo "==> Writing the theme files ($("$DOTFILES_DIR/hypr/scripts/khimaira-theme"))"
"$DOTFILES_DIR/hypr/scripts/khimaira-theme" refresh

if command -v Hyprland >/dev/null 2>&1; then
    echo "==> Validating config for $HOST"
    HYPR_HOST="$HOST" Hyprland --verify-config 2>&1 | sed -n '/Config parsing result/,$p' | sed '/^$/d'
else
    echo "==> Hyprland not installed yet; run the pacman line above, then rerun this script."
fi

echo "==> Done. Log out and pick \"Hyprland\" at the GDM login screen (gear icon)."
