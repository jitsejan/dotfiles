# zsh, set up to feel like fish.
#
# zsh is the everyday shell. This file gives it what made fish nice (Starship,
# autosuggestions, highlighting, a completion menu, dotenv) and keeps the same
# PATH, certificates and aliases as config.fish, which stays in the repo.
#
# ~/.zshrc sources it through a hook that setup_shell.sh adds. The environment
# section runs for every zsh, including tools and scripts; the rest only for
# interactive shells, so scripts don't pick up aliases like grep=rg.

# --- Environment (every zsh) ------------------------------------------------

typeset -U path   # no duplicate PATH entries

# Homebrew: take the first prefix that exists.
# Keep this list identical to brew_prefix() in scripts/lib/common.sh.
for __brew_prefix in "$HOME/homebrew" "$HOME/.brew" "$HOME/Documents/.brew" /opt/homebrew /usr/local; do
  if [[ -x "$__brew_prefix/bin/brew" ]]; then
    path=("$__brew_prefix/bin" "$__brew_prefix/sbin" $path)
    export DOTFILES_BREW_PREFIX="$__brew_prefix"
    break
  fi
done
unset __brew_prefix

path=("$HOME/.local/bin" $path)

# libpq is keg-only, so psql and pg_dump need their directory added explicitly.
[[ -n "$DOTFILES_BREW_PREFIX" && -d "$DOTFILES_BREW_PREFIX/opt/libpq/bin" ]] &&
  path=("$DOTFILES_BREW_PREFIX/opt/libpq/bin" $path)

# TinyTeX is the LaTeX for this machine and puts nothing on PATH by itself.
[[ -d "$HOME/Library/TinyTeX/bin/universal-darwin" ]] &&
  path+=("$HOME/Library/TinyTeX/bin/universal-darwin")

# Corporate TLS interception: point Python and Node at the exported keychain
# roots (see config.fish for how to regenerate the bundle).
if [[ -f "$HOME/.config/certs/aria-ca.pem" ]]; then
  export SSL_CERT_FILE="$HOME/.config/certs/aria-ca.pem"
  export REQUESTS_CA_BUNDLE="$SSL_CERT_FILE"
  export NODE_EXTRA_CA_CERTS="$SSL_CERT_FILE"
fi

# Without admin rights the Xcode licence can't be accepted, and anything that
# compiles through /usr/bin/clang stops at the licence prompt. The Command Line
# Tools have no licence gate, so point the developer tools there instead.
[[ -d /Library/Developer/CommandLineTools ]] &&
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools

# Everything below is for a person typing at a prompt.
[[ -o interactive ]] || return 0

# --- History (fish keeps one shared history) ---------------------------------

HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
[[ -d "${HISTFILE:h}" ]] || mkdir -p "${HISTFILE:h}"
HISTSIZE=50000
SAVEHIST=50000
setopt share_history hist_ignore_all_dups hist_reduce_blanks hist_ignore_space

# Up/Down search history for what's already typed, like fish.
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search

# --- Completion (fish-style menu, case-insensitive) --------------------------

[[ -n "$DOTFILES_BREW_PREFIX" ]] && fpath=("$DOTFILES_BREW_PREFIX/share/zsh/site-functions" $fpath)
autoload -Uz compinit
[[ -d "$HOME/.cache/zsh" ]] || mkdir -p "$HOME/.cache/zsh"
compinit -d "$HOME/.cache/zsh/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

setopt auto_cd interactive_comments no_beep

# --- Aliases (same as config.fish) -------------------------------------------

(( $+commands[bat] )) && alias cat="bat"
(( $+commands[eza] )) && alias ls="eza -alh"
(( $+commands[rg] ))  && alias grep="rg"
(( $+commands[fd] ))  && alias find="fd"

alias ..="cd .."
alias ...="cd ../.."
alias please="sudo"

# --- Tools -------------------------------------------------------------------

# Node comes from fnm on a no-admin machine; --use-on-cd follows .node-version.
(( $+commands[fnm] )) && eval "$(fnm env --use-on-cd --shell zsh)"

(( $+commands[starship] )) && eval "$(starship init zsh)"

if (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
  alias cd="z"
fi

# Ctrl-R (history), Ctrl-T (file finder), Alt-C (cd)
(( $+commands[fzf] )) && source <(fzf --zsh)

# --- dotenv (same as the fish function) --------------------------------------

# dotenv [file]: export NAME=value lines from a file (default .env). Comments and
# blank lines are skipped, surrounding quotes trimmed.
dotenv() {
  local file="${1:-.env}" line key value
  if [[ ! -f "$file" ]]; then
    echo "dotenv: $file not found" >&2
    return 1
  fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ '^[[:space:]]*(#|$)' ]] && continue
    key="${line%%=*}"
    value="${line#*=}"
    key="${${key#export }// /}"
    [[ "$key" =~ '^[A-Za-z_][A-Za-z0-9_]*$' ]] || continue
    value="${value#\"}"; value="${value%\"}"
    value="${value#\'}"; value="${value%\'}"
    export "$key=$value"
  done < "$file"
}

# Load a directory's .env on cd, like fish's __auto_dotenv.
__auto_dotenv() { [[ -f .env ]] && dotenv .env; }
autoload -Uz add-zsh-hook
add-zsh-hook chpwd __auto_dotenv

# --- Plugins: fish's autosuggestions and syntax highlighting -----------------

# From Homebrew when it's installed there, otherwise from a git clone in
# ~/.local/share/zsh/plugins (the no-admin fallback). Highlighting goes last.
__zsh_plugin() {
  local name="$1" dir
  for dir in "$DOTFILES_BREW_PREFIX/share/$name" "$HOME/.local/share/zsh/plugins/$name"; do
    [[ -f "$dir/$name.zsh" ]] && { source "$dir/$name.zsh"; return 0; }
  done
  return 1
}
__zsh_plugin zsh-autosuggestions
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
__zsh_plugin zsh-syntax-highlighting
unfunction __zsh_plugin
