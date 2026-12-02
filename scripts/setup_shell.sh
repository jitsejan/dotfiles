#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

# zsh is the shell: it's the macOS default login shell, so there's nothing to
# chsh and nothing that needs admin. .config/zsh/zshrc.zsh gives it what made
# fish nice (prompt, autosuggestions, highlighting, menus, dotenv). Fish's config
# stays in the repo; .config/zsh/launch-fish.zsh still works if sourced by hand.

step "Setting up zsh as the interactive shell..."

activate_brew || true

ZSHRC="$HOME/.zshrc"
PLUGIN_DIR="$HOME/.local/share/zsh/plugins"

# --- Login shell --------------------------------------------------------------

check_login_shell() {
  local current
  current="$(dscl . -read ~/ UserShell 2>/dev/null | awk '{print $2}')"
  if [[ "$current" == */zsh ]]; then
    ok "zsh is the login shell"
  else
    # /bin/zsh is already in /etc/shells, so chsh needs only your own password.
    warn "login shell is ${current:-unknown}, not zsh"
    manual_step "Run 'chsh -s /bin/zsh' to make zsh the login shell."
  fi
}

# --- Plugins -------------------------------------------------------------------

# zsh-autosuggestions and zsh-syntax-highlighting are plain zsh scripts. Use the
# Homebrew copies when they're there; otherwise clone them into a user directory,
# which needs neither admin nor a working Homebrew.
install_plugins() {
  local prefix name
  prefix="$(brew_prefix 2>/dev/null)" || prefix=""
  for name in zsh-autosuggestions zsh-syntax-highlighting; do
    if [[ -n "$prefix" && -f "$prefix/share/$name/$name.zsh" ]]; then
      ok "$name (Homebrew)"
    elif [[ -f "$PLUGIN_DIR/$name/$name.zsh" ]]; then
      ok "$name ($PLUGIN_DIR)"
    elif command -v git >/dev/null 2>&1; then
      mkdir -p "$PLUGIN_DIR"
      if git clone -q --depth 1 "https://github.com/zsh-users/$name.git" "$PLUGIN_DIR/$name"; then
        ok "$name cloned into $PLUGIN_DIR"
      else
        warn "could not clone $name — zsh works without it"
      fi
    else
      warn "git not found — skipping $name"
    fi
  done
}

# --- ~/.zshrc hook -------------------------------------------------------------

hook_zsh_config() {
  local marker="# >>> dotfiles: zsh config >>>"

  if [[ ! -f "$HOME/.config/zsh/zshrc.zsh" ]]; then
    warn "~/.config/zsh/zshrc.zsh missing — bootstrap symlinks it; run the symlink step first."
    return 0
  fi

  if grep -qF "$marker" "$ZSHRC" 2>/dev/null; then
    ok "~/.zshrc already loads the zsh config"
  else
    step "Appending the zsh config hook to ~/.zshrc..."
    cat >> "$ZSHRC" <<'BLOCK'

# >>> dotfiles: zsh config >>>
# Prompt, PATH, aliases and plugins live in the dotfiles repo.
[ -f "$HOME/.config/zsh/zshrc.zsh" ] && source "$HOME/.config/zsh/zshrc.zsh"
# <<< dotfiles: zsh config <<<
BLOCK
    ok "~/.zshrc now loads .config/zsh/zshrc.zsh"
  fi

  # Machines set up before the switch still have the fish handoff, which would
  # exec fish before the hook above is reached. ~/.zshrc isn't tracked, so point
  # at it rather than editing someone's file behind their back.
  if grep -qE '^[^#]*launch-fish\.zsh' "$ZSHRC" 2>/dev/null; then
    warn "~/.zshrc still hands off to fish"
    manual_step "Comment out the 'launch-fish.zsh' line in ~/.zshrc (the 'dotfiles: fish handoff' block)."
  fi
}

check_login_shell
install_plugins
hook_zsh_config
