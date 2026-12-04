# Brewfile — the source of truth for installed software.
#
# This file is Ruby, which lets one Brewfile serve two machines. On a Mac where
# the user is a local admin everything below is installed. On a Mac without admin
# rights, bootstrap.sh exports HOMEBREW_DOTFILES_NO_ADMIN=1 and the handful of
# entries that genuinely require sudo are swapped for user-installable equivalents.
#
# The variable must carry the HOMEBREW_ prefix: `brew` sanitizes its subprocess
# environment and drops anything not prefixed that way, so a plain
# DOTFILES_NO_ADMIN would silently arrive here as nil and the branch below would
# quietly take the admin path.
#
# An entry belongs in the no-admin exclusion list only if it CANNOT install without
# sudo — in practice that means casks whose artifact is a `.pkg` installer, plus
# Docker Desktop, which installs a privileged helper on first launch. Casks that
# ship a plain `.app` install fine into ~/Applications and stay in the common list.
no_admin = ENV["HOMEBREW_DOTFILES_NO_ADMIN"] == "1"

# Install a cask unless the app is already present outside Homebrew's control.
# A managed Mac (the same Mac that has no admin rights) gets Chrome, Edge and
# friends pushed into /Applications by IT. Without this guard `brew bundle`
# happily installs a second copy into ~/Applications, which then shadows the
# managed one in Spotlight and drifts out of date separately.
# Several names may be accepted for one cask: iTerm ships as "iTerm.app" from
# Homebrew but a hand-installed copy is often named "iTerm 2.app", and installing
# the cask alongside it produces two of the same app in the Dock.
# A copy Homebrew installed itself (the cask is in the Caskroom) still counts as
# tracked; otherwise the cask would skip its own app and `brew bundle cleanup`
# would offer to remove it.
def cask_unless_present(token, *app_names)
  prefix = ENV["HOMEBREW_PREFIX"] || `brew --prefix`.strip
  return cask(token) if File.directory?(File.join(prefix, "Caskroom", token))

  dirs = [File.expand_path("~/Applications"), "/Applications"]
  found = app_names.find { |a| dirs.any? { |d| File.directory?(File.join(d, a)) } }
  if found
    puts "Skipping cask #{token} - #{found} is already installed outside Homebrew"
  else
    cask token
  end
end

# Taps
tap "hashicorp/tap"   # terraform — see the Core Development Tools note below
tap "protonpass/tap"  # pass-cli, see Secrets & Encryption
# Homebrew refuses formulae from third-party taps until they are trusted;
# scripts/install_brew.sh trusts every tap-qualified formula below before
# `brew bundle` runs.

# Shell & Terminal
# zsh is the shell (macOS default, no chsh, no admin). These two give it the
# autosuggestions and syntax highlighting that fish had built in; both pour
# (:any_skip_relocation, no llvm build dep). scripts/setup_shell.sh prefers
# these copies and clones them into ~/.local/share/zsh/plugins if brew has
# not run yet.
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "starship"
cask_unless_present "iterm2", "iTerm.app", "iTerm 2.app"

# Core Development Tools
brew "act"
brew "awscli"
brew "dockutil"
brew "duckdb"
# harlequin (terminal client for DuckDB/Postgres) is deliberately NOT here: it
# comes from pipx in scripts/install_python_tools.sh. The formula depends on
# apache-arrow, which needs llvm at runtime, and llvm has no relocatable bottle —
# in a user prefix that is a multi-hour LLVM source build. See #114.
brew "gh"
brew "git"
brew "git-filter-repo"
brew "pipx"
brew "libpq"        # psql + client libs only — no local server is ever run
# HashiCorp relicensed Terraform to the BUSL, so homebrew-core dropped the
# formula. `brew "terraform"` now resolves to nothing and `brew bundle` skips it
# silently — it must be tap-qualified or it is never installed.
brew "hashicorp/tap/terraform"
brew "terragrunt"
brew "uv"
brew "tmux"
cask "gcloud-cli"   # user-space install script, no sudo needed

# Node runtime.
# homebrew-core's `node` bottle is stamped for /opt/homebrew, so in a user prefix
# Homebrew builds node from source — and node's build pulls in LLVM, which also
# has no relocatable bottle. That cascade is a multi-hour compile. fnm has a
# `:any_skip_relocation` bottle and fetches upstream's prebuilt Node binaries, so
# it installs in seconds. scripts/install_node.sh drives it before `brew bundle`
# reaches the npm entries below.
if no_admin
  brew "fnm"           # Node version manager; provides node + npm
else
  brew "node"
end

# Container runtime.
# Docker Desktop installs a privileged helper the first time it launches, which
# needs an admin password. colima gives the same `docker` CLI on a user-owned
# Lima VM and needs no admin at all.
if no_admin
  brew "colima"          # Docker-compatible container runtime in a user VM
  brew "docker"          # docker CLI only (the daemon comes from colima)
  brew "docker-compose"
else
  cask "docker-desktop"
end

# opencode — same reason as node: the formula has no relocatable bottle and its
# build needs LLVM. Upstream also ships it on npm as a prebuilt package, which is
# what the no-admin branch uses instead.
unless no_admin
  brew "opencode"      # AI coding agent for the terminal
end

# Secrets & Encryption
# All three have `:any_skip_relocation` bottles, so they pour into the user
# prefix rather than compiling. openbao lists llvm as a *build* dependency, but
# that never matters while its bottle pours — don't let the dependency list scare
# you off it.
brew "age"          # file encryption, used as the SOPS backend
brew "sops"         # encrypted config/secret files
brew "openbao"      # secrets management (Vault fork)
# Proton Pass CLI: `pass-cli run --env-file` and `pass-cli inject` resolve
# pass://vault/item/field references at run time, so .env files hold references
# instead of values. The formula installs Proton's prebuilt binary (sha256
# pinned, no dependencies), so nothing compiles in the user prefix.
brew "protonpass/tap/pass-cli"

# Command Line Utilities
brew "bat"          # cat replacement
brew "btop"         # resource monitor
brew "cmatrix"      # terminal matrix animation
brew "eza"          # ls replacement
brew "fd"           # find replacement
brew "fzf"          # fuzzy finder
brew "glab"         # GitLab CLI
brew "glow"         # markdown renderer
brew "jq"           # JSON processor
brew "oha"          # HTTP load generator with a TUI
brew "qpdf"         # PDF transform & inspect
brew "ripgrep"      # grep replacement
brew "shellcheck"   # lint scripts/*.sh (matches CI)
brew "tree"         # directory tree display
brew "zoxide"       # cd replacement

# Development Applications
cask "bruno"                # API client (open-source Postman alternative)
cask "fork"
cask "visual-studio-code"

# Productivity & Utilities
cask "rectangle"            # window management
cask "obsidian"             # note taking
cask "granola"              # AI meeting notepad — plain .app, installs to ~/Applications without admin
cask "libreoffice"          # office suite

# Browsers — usually pre-installed by IT on a managed Mac, so only install a
# copy if one isn't already there.
cask_unless_present "google-chrome", "Google Chrome.app"

# AI Tools
cask "chatgpt"
cask "claude"

# Document Processing
brew "pandoc"
# librsvg (rsvg-convert) and poppler (pdftotext, pdfimages, pdfinfo) are
# commented out, not removed. Re-adding them is the third time, so the measured
# reason is here rather than in a commit nobody reads.
#
# Neither pours in this prefix, and between them they queue ELEVEN source
# builds: gobject-introspection, gdk-pixbuf, libthai, libx11, python@3.15,
# openssl@4, git, gnupg, gpgme, libpq and poppler itself. An earlier note here
# claimed poppler was "a short compile" because it has no llvm build dep. True
# about llvm, wrong about the cost: the cascade arrives through the GTK stack
# instead, and it rebuilds the toolchain git and python included.
#
# It also does not finish. gobject-introspection runs `python -m venv` during
# its build, which dies inside Homebrew's sandbox because this prefix sits in
# ~/Documents. HOMEBREW_NO_SANDBOX=1 does not lift it.
#
# Two separate causes, easy to conflate:
#   - Pouring fails on prefix LENGTH. This prefix is 46 characters; the bottles
#     reserve 13, which is exactly len("/opt/homebrew"). No path under
#     /Users/<name>/ can ever be that short, so moving the prefix does not make
#     these pour. Only admin and /opt/homebrew would.
#   - Building fails on prefix LOCATION, inside ~/Documents, which breaks the
#     sandbox. Moving the prefix to ~/.brew would fix this one.
# So relocating the prefix would make the compiles succeed, not avoid them.
#
# If SVG or PDF conversion is ever needed, reach for a user-scoped tool that
# needs no prefix relocation rather than un-commenting these.
# brew "librsvg"
# brew "poppler"

# Fonts
cask "font-jetbrains-mono-nerd-font"

# Deliberately not tracked: zoom, windows-app, intune-company-portal and mactex.
# All four ship .pkg installers that need an admin password, and none of them are
# wanted — zoom and the VDI client aren't needed, Intune enrolment is IT's job,
# and pandoc + tinytex (which installs into $HOME) covers LaTeX without admin.
# Don't reintroduce them as "missing" drift.
#
# Also deliberately untracked: ghostty and microsoft-edge. iTerm2 replaced
# Ghostty as the one terminal (see docs/setup.md), and Edge isn't wanted even
# where IT has already pushed a copy. Both may still be present on disk; neither
# should come back as drift.

# VS Code Extensions
#
# These stay the single source of truth, but `brew bundle` cannot install them on
# a network that re-signs TLS: it shells out to `code`, and brew sanitizes its
# subprocess environment, dropping NODE_EXTRA_CA_CERTS. Electron then rejects the
# marketplace certificate with "self signed certificate in certificate chain".
# scripts/install_vscode_extensions.sh reads this same list (by evaluating the
# Brewfile's admin branch) and installs them with the CA variable intact.
unless no_admin
vscode "atlassian.atlascode"
vscode "hashicorp.terraform"
vscode "jebbs.plantuml"
vscode "monokai.theme-monokai-pro-vscode"
vscode "ms-python.debugpy"
vscode "ms-python.python"
vscode "ms-python.vscode-pylance"
vscode "ms-python.vscode-python-envs"
vscode "ms-toolsai.jupyter"
vscode "ms-toolsai.jupyter-keymap"
vscode "ms-toolsai.jupyter-renderers"
vscode "ms-toolsai.vscode-jupyter-cell-tags"
vscode "ms-toolsai.vscode-jupyter-slideshow"
vscode "mechatroner.rainbow-csv"
vscode "ms-vscode.makefile-tools"
vscode "ms-vscode.sublime-keybindings"
vscode "openai.chatgpt"
vscode "openai.codex-audio"
vscode "redhat.vscode-yaml"
vscode "vstirbu.vscode-mermaid-preview"
end

# npm Global Packages
#
# `brew bundle` resolves an `npm` entry by installing the *Homebrew* node
# formula, regardless of a node already being on PATH. On a user prefix that
# formula has no relocatable bottle and its build pulls in LLVM — the exact
# multi-hour compile the fnm swap above exists to avoid. So on a no-admin
# machine the npm globals are installed by scripts/install_apps.sh using fnm's
# node instead, and are listed here only for the admin path.
unless no_admin
  npm "@anthropic-ai/claude-code"
  npm "@mermaid-js/mermaid-cli"
  npm "pptxgenjs"
end
