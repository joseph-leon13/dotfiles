#!/usr/bin/env bash
# Symlink dotfiles into place. Run from the dotfiles repo root.
# Usage: ./install.sh

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"

link() {
    local src="$DOTFILES_DIR/$1"
    local dest="$2"

    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        echo "Backing up existing $dest → ${dest}.bak"
        mv "$dest" "${dest}.bak"
    fi

    mkdir -p "$(dirname "$dest")"
    # -n: replace an existing symlink-to-directory instead of following it
    # (plain -sf created a stray self-link inside the repo, e.g. kitty/kitty).
    ln -sfn "$src" "$dest"
    echo "Linked $dest → $src"
}

link "nvim"  "$HOME/.config/nvim"
link "kitty" "$HOME/.config/kitty"
link "tmux"  "$HOME/.config/tmux"

# Claude Code — symlink individual files/dirs, not the whole .claude/
# (Claude Code manages its own cache, sessions, etc. in ~/.claude/)
link "claude/CLAUDE.md"  "$HOME/.claude/CLAUDE.md"
link "claude/rules"      "$HOME/.claude/rules"
link "claude/commands"   "$HOME/.claude/commands"

# Scripts
mkdir -p "$HOME/bin"
link "bin/roster" "$HOME/bin/roster"
link "bin/kh-tmux" "$HOME/bin/kh-tmux"
link "bin/kh-pane" "$HOME/bin/kh-pane"

echo ""
echo "Done. Open a new terminal and run 'nvim' to install plugins."
